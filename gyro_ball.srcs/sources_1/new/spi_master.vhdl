library ieee;
use ieee.std_logic_1164.all;

-- SPI master, mode 0 (CPOL = 0, CPHA = 0), MSB first, 8-bit frames.
--
-- Multi-byte transactions: keep cs_hold = '1' for every byte except the last; CS stays low 
--   between bytes and is released after the byte that ends with cs_hold = '0'.
--
-- Handshake: din is captured on the clk edge where start = '1' and the master
-- is idle. done pulses for one clk cycle when dout is valid.

entity spi_master is
  generic (
    sclk_half : positive := 1  -- clk cycles per SCLK half-period
  );
  port (
    clk     : in std_logic;
    rst     : in std_logic;

    start   : in std_logic;
    busy    : out std_logic;
    done    : out std_logic;
    cs_hold : in std_logic;

    miso    : in std_logic;
    mosi    : out std_logic;
    sclk    : out std_logic;
    cs_n    : out std_logic;

    din     : in std_logic_vector(7 downto 0);
    dout    : out std_logic_vector(7 downto 0)
  );
end spi_master;

architecture behavioral of spi_master is

  type state is (
    ST_IDLE,
    ST_LOAD,      
    ST_TRANSFER,
    ST_DONE
  );
  signal curr_state : state := ST_IDLE;

  signal tx_shift : std_logic_vector(7 downto 0) := (others => '0');
  signal rx_shift : std_logic_vector(7 downto 0) := (others => '0');
  signal bit_cnt  : integer range 0 to 7 := 0;
  signal clk_cnt  : integer range 0 to sclk_half - 1 := 0;

  signal v_sclk : std_logic := '0';  -- CPOL = 0
  signal v_mosi : std_logic := '0';
  signal v_cs_n : std_logic := '1';
  signal v_busy : std_logic := '0';
  signal v_done : std_logic := '0';
  signal v_dout : std_logic_vector(7 downto 0) := (others => '0');

begin

  -- All pin outputs come straight from registers (glitch-free SCLK/CS)
  sclk <= v_sclk;
  mosi <= v_mosi;
  cs_n <= v_cs_n;
  busy <= v_busy;
  done <= v_done;
  dout <= v_dout;

  process(clk)
  begin
    if rising_edge(clk) then
      v_done <= '0';

      if (rst = '1') then
        curr_state <= ST_IDLE;
        tx_shift   <= (others => '0');
        rx_shift   <= (others => '0');
        bit_cnt    <= 0;
        clk_cnt    <= 0;
        v_sclk     <= '0';
        v_mosi     <= '0';
        v_cs_n     <= '1';
        v_busy     <= '0';
        v_done     <= '0';
        v_dout     <= (others => '0');
      else
        case curr_state is

          when ST_IDLE =>
            v_sclk  <= '0';
            clk_cnt <= 0;
            v_busy  <= '0';
            -- Keep CS low between bytes of a multi-byte transaction
            v_cs_n  <= not cs_hold;

            if (start = '1') then
              v_busy     <= '1';
              v_cs_n     <= '0';
              tx_shift   <= din;
              v_mosi     <= din(7);  -- CPHA = 0 required first bit valid before 1st edge
              bit_cnt    <= 7;
              curr_state <= ST_LOAD;
            end if;

          when ST_LOAD =>
            -- Wait one SCLK half-period with CS low before the first rising edge
            if (clk_cnt = sclk_half - 1) then
              clk_cnt    <= 0;
              curr_state <= ST_TRANSFER;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          when ST_TRANSFER =>
            if (clk_cnt = sclk_half - 1) then
              clk_cnt <= 0;

              if (v_sclk = '0') then
                -- Rising edge: sample MISO
                v_sclk   <= '1';
                rx_shift <= rx_shift(6 downto 0) & miso;
              else
                -- Falling edge: serve the next MOSI bit 
                v_sclk <= '0';
                if (bit_cnt = 0) then
                  curr_state <= ST_DONE;
                else
                  bit_cnt  <= bit_cnt - 1;
                  tx_shift <= tx_shift(6 downto 0) & '0';
                  v_mosi   <= tx_shift(6);
                end if;
              end if;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          when ST_DONE =>
            v_dout     <= rx_shift;
            v_done     <= '1';
            v_busy     <= '0';
            v_sclk     <= '0';
            v_cs_n     <= not cs_hold;
            curr_state <= ST_IDLE;

        end case;
      end if;
    end if;
  end process;

end behavioral;