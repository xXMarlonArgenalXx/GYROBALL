library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity renderer is
    port (
        pixel_x  : in integer range 0 to 1055;
        pixel_y  : in integer range 0 to 627;
        video_on : in std_logic;

        ball_x   : in integer range 0 to 799;
        ball_y   : in integer range 0 to 599;

        red      : out std_logic_vector(3 downto 0);
        green    : out std_logic_vector(3 downto 0);
        blue     : out std_logic_vector(3 downto 0)
    );
end renderer;

architecture Behavioral of renderer is

    constant BORDER_WIDTH : integer := 20;
    constant BALL_RADIUS  : integer := 12;

    signal border_on : std_logic;
    signal ball_on   : std_logic;

    signal dx : integer range -799 to 1055;
    signal dy : integer range -599 to 627;

begin

    -- Draw the border
    border_on <= '1' when (
        pixel_x < BORDER_WIDTH or
        pixel_x >= 800 - BORDER_WIDTH or
        pixel_y < BORDER_WIDTH or
        pixel_y >= 600 - BORDER_WIDTH
    ) else '0';

    -- Calculate distance from ball center
    dx <= pixel_x - ball_x;
    dy <= pixel_y - ball_y;

    -- Draw the circular ball
    ball_on <= '1' when (
        dx * dx + dy * dy <= BALL_RADIUS * BALL_RADIUS
    ) else '0';

    -- Assign pixel colors
    process(video_on, border_on, ball_on)
    begin

        if video_on = '0' then

            -- VGA blanking
            red   <= "0000";
            green <= "0000";
            blue  <= "0000";

        elsif border_on = '1' then

            -- White border
            red   <= "1111";
            green <= "1111";
            blue  <= "1111";

        elsif ball_on = '1' then

            -- Yellow ball
            red   <= "1111";
            green <= "1111";
            blue  <= "0000";

        else

            -- Black background
            red   <= "0000";
            green <= "0000";
            blue  <= "0000";

        end if;

    end process;

end Behavioral;
