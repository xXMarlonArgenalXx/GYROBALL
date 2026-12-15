library ieee;
use ieee.std_logic_1164.all;

-- ADXL362 controller
--   1. wait power_up_cycles for sensor to power up            
--   2. write SOFT_RESET  (0x1F) <= 0x52   : 0x0A 0x1F 0x52
--   3. wait reset_cycles (~0.5 ms)
--   4. write POWER_CTL   (0x2D) <= 0x02   : 0x0A 0x2D 0x02  (measurement mode)
--   5. loop forever:
--        wait sample_cycles
--        burst read XDATA_L..ZDATA_H      : 0x0B 0x0E + 6 dummy bytes
--


entity acl is
  generic (
    -- Delays in clk cycles (clk = 5 MHz -> 5000 cycles per ms)
    power_up_cycles : positive := 50_000;  -- 10 ms
    reset_cycles    : positive := 5_000;   -- 1 ms
    sample_cycles   : positive := 50_000   -- 10 ms -> 100 Hz, matches ODR
  );
  port (
    clk        : in std_logic;   -- 5 MHz from clk_wiz_0
    rst        : in std_logic;

    acl_miso   : in std_logic;
    acl_mosi   : out std_logic;
    acl_sclk   : out std_logic;
    acl_csn    : out std_logic;
    acl_int    : in std_logic_vector(1 downto 0);

    acl_x      : out std_logic_vector(11 downto 0);
    acl_y      : out std_logic_vector(11 downto 0);
    acl_z      : out std_logic_vector(11 downto 0);
    acl_valid  : out std_logic
  );
end acl;

architecture behavioral of acl is

  component spi_master is
    generic (
      sclk_half : positive := 1
    );
    port (
      clk : in std_logic;
      rst : in std_logic;

      start : in std_logic;
      busy : out std_logic;
      done : out std_logic;
      cs_hold : in std_logic;

      miso : in std_logic;
      mosi : out std_logic;
      sclk : out std_logic;
      cs_n : out std_logic;

      din : in std_logic_vector (7 downto 0);
      dout : out std_logic_vector (7 downto 0)
    );
  end component;

  -- ADXL362 SPI commands
  constant CMD_WRITE    : std_logic_vector(7 downto 0) := x"0A";
  constant CMD_READ     : std_logic_vector(7 downto 0) := x"0B";
  -- ADXL362 registers
  constant REG_XDATA_L  : std_logic_vector(7 downto 0) := x"0E";
  constant REG_SOFT_RST : std_logic_vector(7 downto 0) := x"1F";
  constant REG_PWR_CTL  : std_logic_vector(7 downto 0) := x"2D";
  -- Values
  constant SOFT_RST_KEY : std_logic_vector(7 downto 0) := x"52";
  constant PWR_MEASURE  : std_logic_vector(7 downto 0) := x"02";

  
  type t_txn is (
    TXN_SOFT_RESET, 
    TXN_POWER_CTL, 
    TXN_READ_XYZ
  );

  type t_state is (
    ST_DELAY,      -- count down, then start the next transaction
    ST_START,      -- present byte + start pulse to spi_master
    ST_WAIT_DONE   -- wait for that byte to finish
  );

  type t_buf is array (0 to 7) of std_logic_vector(7 downto 0);

  signal state     : t_state := ST_DELAY;
  signal txn       : t_txn   := TXN_SOFT_RESET;
  signal delay_cnt : integer range 0 to 2**24 - 1 := 0;
  signal byte_idx  : integer range 0 to 7 := 0;
  signal rx_buf    : t_buf := (others => (others => '0'));

  -- spi_master interface
  signal start   : std_logic := '0';
  signal busy    : std_logic;
  signal done    : std_logic;
  signal cs_hold : std_logic := '0';
  signal din     : std_logic_vector(7 downto 0) := (others => '0');
  signal dout    : std_logic_vector(7 downto 0);

  signal x_reg, y_reg, z_reg : std_logic_vector(11 downto 0) := (others => '0');
  signal valid_reg : std_logic := '0';

  -- Number of bytes in each transaction
  function txn_len (t : t_txn) return integer is
  begin
    case t is
      when TXN_SOFT_RESET => return 3;
      when TXN_POWER_CTL  => return 3;
      when TXN_READ_XYZ   => return 8;
    end case;
  end function;

  -- Byte to send at position i of each transaction
  function txn_byte (t : t_txn; i : integer) return std_logic_vector is
  begin
    case t is
      when TXN_SOFT_RESET =>
        case i is
          when 0      => return CMD_WRITE;
          when 1      => return REG_SOFT_RST;
          when others => return SOFT_RST_KEY;
        end case;
      when TXN_POWER_CTL =>
        case i is
          when 0      => return CMD_WRITE;
          when 1      => return REG_PWR_CTL;
          when others => return PWR_MEASURE;
        end case;
      when TXN_READ_XYZ =>
        case i is
          when 0      => return CMD_READ;
          when 1      => return REG_XDATA_L;
          when others => return x"00";  -- dummy bytes clock data out
        end case;
    end case;
  end function;

begin

  acl_x     <= x_reg;
  acl_y     <= y_reg;
  acl_z     <= z_reg;
  acl_valid <= valid_reg;

  process(clk)
  begin
    if rising_edge(clk) then
      start     <= '0';
      valid_reg <= '0';

      if (rst = '1') then
        state     <= ST_DELAY;
        txn       <= TXN_SOFT_RESET;
        delay_cnt <= power_up_cycles - 1;
        byte_idx  <= 0;
        cs_hold   <= '0';
        din       <= (others => '0');
      else
        case state is

          when ST_DELAY =>
            if (delay_cnt = 0) then
              byte_idx <= 0;
              state    <= ST_START;
            else
              delay_cnt <= delay_cnt - 1;
            end if;

          when ST_START =>
            din   <= txn_byte(txn, byte_idx);
            start <= '1';
            -- Keep CS low until the last byte of the transaction
            if (byte_idx = txn_len(txn) - 1) then
              cs_hold <= '0';
            else
              cs_hold <= '1';
            end if;
            state <= ST_WAIT_DONE;

          when ST_WAIT_DONE =>
            if (done = '1') then
              rx_buf(byte_idx) <= dout;

              if (byte_idx = txn_len(txn) - 1) then
                -- Transaction finished
                case txn is
                  when TXN_SOFT_RESET =>
                    txn       <= TXN_POWER_CTL;
                    delay_cnt <= reset_cycles - 1;
                  when TXN_POWER_CTL =>
                    txn       <= TXN_READ_XYZ;
                    delay_cnt <= sample_cycles - 1;
                  when TXN_READ_XYZ =>
                    -- Bytes 2..7 = XL, XH, YL, YH, ZL, ZH (last one is dout)
                    x_reg <= rx_buf(3)(3 downto 0) & rx_buf(2);
                    y_reg <= rx_buf(5)(3 downto 0) & rx_buf(4);
                    z_reg <= dout(3 downto 0)      & rx_buf(6);
                    valid_reg <= '1';
                    delay_cnt <= sample_cycles - 1;
                end case;
                state <= ST_DELAY;
              else
                byte_idx <= byte_idx + 1;
                state    <= ST_START;
              end if;
            end if;

        end case;
      end if;
    end if;
  end process;

  u_spi_master : spi_master
    generic map (
      sclk_half => 1   -- 5 MHz / 2 = 2.5 MHz SCLK
    )
    port map (
      clk => clk,
      rst => rst,
      start => start,
      busy => busy,
      done => done,
      cs_hold => cs_hold,
      miso => acl_miso,
      mosi => acl_mosi,
      sclk => acl_sclk,
      cs_n => acl_csn,
      din => din,
      dout => dout
    );

end behavioral;