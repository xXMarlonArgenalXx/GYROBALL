
library ieee;
use ieee.std_logic_1164.all;

entity vga_sync is
    port (
        clk         : in std_logic;
        rst         : in std_logic;

        hsync       : out std_logic;
        vsync       : out std_logic;
        video_on    : out std_logic;
        frame_tick  : out std_logic;

        pixel_x     : out integer range 0 to 1055;
        pixel_y     : out integer range 0 to 627
    );
end vga_sync;

architecture rtl of vga_sync is

    constant H_VISIBLE : integer := 800;
    constant H_FRONT   : integer := 40;
    constant H_SYNC    : integer := 128;
    constant H_BACK    : integer := 88;
    constant H_TOTAL   : integer := 1056;

    constant V_VISIBLE : integer := 600;
    constant V_FRONT   : integer := 1;
    constant V_SYNC    : integer := 4;
    constant V_BACK    : integer := 23;
    constant V_TOTAL   : integer := 628;

    signal h_count : integer range 0 to H_TOTAL-1 := 0;
    signal v_count : integer range 0 to V_TOTAL-1 := 0;

begin

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                h_count <= 0;
                v_count <= 0;

            elsif h_count = H_TOTAL-1 then
                h_count <= 0;

                if v_count = V_TOTAL-1 then
                    v_count <= 0;
                else
                    v_count <= v_count + 1;
                end if;

            else
                h_count <= h_count + 1;
            end if;
        end if;
    end process;

    hsync <= '1' when
        h_count >= H_VISIBLE + H_FRONT and
        h_count < H_VISIBLE + H_FRONT + H_SYNC
        else '0';

    vsync <= '1' when
        v_count >= V_VISIBLE + V_FRONT and
        v_count < V_VISIBLE + V_FRONT + V_SYNC
        else '0';

    video_on <= '1' when
        h_count < H_VISIBLE and
        v_count < V_VISIBLE
        else '0';

    frame_tick <= '1' when
        h_count = H_TOTAL-1 and
        v_count = V_VISIBLE-1
        else '0';

    pixel_x <= h_count;
    pixel_y <= v_count;

end rtl;
