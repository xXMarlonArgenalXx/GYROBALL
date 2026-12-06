
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity motion_controller is
    port (
        clk         : in std_logic;
        rst         : in std_logic;
        frame_tick  : in std_logic;

        accel_x     : in std_logic_vector(11 downto 0);
        accel_y     : in std_logic_vector(11 downto 0);

        ball_x      : out integer range 0 to 799;
        ball_y      : out integer range 0 to 599
    );
end motion_controller;

architecture rtl of motion_controller is

    constant RADIUS   : integer := 12;
    constant SCALE    : integer := 256;
    constant MAX_VEL  : integer := 12 * SCALE;
    constant DEADZONE : integer := 40;

    signal pos_x : integer range 0 to 800*SCALE
        := 400*SCALE;
    signal pos_y : integer range 0 to 600*SCALE
        := 300*SCALE;

    signal vel_x : integer range -MAX_VEL to MAX_VEL := 0;
    signal vel_y : integer range -MAX_VEL to MAX_VEL := 0;

    function clamp(v, lo, hi : integer)
        return integer is
    begin
        if v < lo then
            return lo;
        elsif v > hi then
            return hi;
        else
            return v;
        end if;
    end function;

begin

    process(clk)
        variable ax, ay : integer;
        variable vx, vy : integer;
        variable px, py : integer;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                pos_x <= 400*SCALE;
                pos_y <= 300*SCALE;
                vel_x <= 0;
                vel_y <= 0;

            elsif frame_tick = '1' then

                ax := to_integer(signed(accel_x));
                ay := to_integer(signed(accel_y));

                -- Ignore small sensor fluctuations
                if abs(ax) < DEADZONE then
                    ax := 0;
                end if;

                if abs(ay) < DEADZONE then
                    ay := 0;
                end if;

                -- Acceleration and friction
                vx := (vel_x * 15) / 16 + ax / 4;
                vy := (vel_y * 15) / 16 + ay / 4;

                -- Limit maximum speed
                vx := clamp(vx, -MAX_VEL, MAX_VEL);
                vy := clamp(vy, -MAX_VEL, MAX_VEL);

                -- Update position
                px := pos_x + vx;
                py := pos_y + vy;

                -- Horizontal boundaries
                if px < RADIUS*SCALE then
                    px := RADIUS*SCALE;
                    vx := 0;
                elsif px > (799-RADIUS)*SCALE then
                    px := (799-RADIUS)*SCALE;
                    vx := 0;
                end if;

                -- Vertical boundaries
                if py < RADIUS*SCALE then
                    py := RADIUS*SCALE;
                    vy := 0;
                elsif py > (599-RADIUS)*SCALE then
                    py := (599-RADIUS)*SCALE;
                    vy := 0;
                end if;

                pos_x <= px;
                pos_y <= py;
                vel_x <= vx;
                vel_y <= vy;

            end if;
        end if;
    end process;

    ball_x <= pos_x / SCALE;
    ball_y <= pos_y / SCALE;

end rtl;
