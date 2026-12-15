LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY vga_sync IS
	PORT (
		pixel_clk : IN STD_LOGIC;
		red_in    : IN STD_LOGIC_VECTOR (3 DOWNTO 0);
		green_in  : IN STD_LOGIC_VECTOR (3 DOWNTO 0);
		blue_in   : IN STD_LOGIC_VECTOR (3 DOWNTO 0);
		red_out   : OUT STD_LOGIC_VECTOR (3 DOWNTO 0);
		green_out : OUT STD_LOGIC_VECTOR (3 DOWNTO 0);
		blue_out  : OUT STD_LOGIC_VECTOR (3 DOWNTO 0);
		hsync     : OUT STD_LOGIC;
		vsync     : OUT STD_LOGIC;
		pixel_row : OUT STD_LOGIC_VECTOR (10 DOWNTO 0);
		pixel_col : OUT STD_LOGIC_VECTOR (10 DOWNTO 0)
	);
END vga_sync;

ARCHITECTURE Behavioral OF vga_sync IS
	SIGNAL h_cnt : UNSIGNED (10 DOWNTO 0) := (others => '0');
	SIGNAL v_cnt : UNSIGNED (10 DOWNTO 0) := (others => '0');

    CONSTANT H      : INTEGER := 800;
    CONSTANT V      : INTEGER := 600;
    CONSTANT H_FP   : INTEGER := 40;
    CONSTANT H_BP   : INTEGER := 88;
    CONSTANT H_SYNC : INTEGER := 128;
    CONSTANT V_FP   : INTEGER := 1;
    CONSTANT V_BP   : INTEGER := 23;
    CONSTANT V_SYNC : INTEGER := 4;

BEGIN
    -- Send the current pixel coordinates to the graphics module
    pixel_col <= STD_LOGIC_VECTOR(h_cnt);
    pixel_row <= STD_LOGIC_VECTOR(v_cnt);
	sync_pr : PROCESS (pixel_clk)
		VARIABLE video_on : STD_LOGIC;
		VARIABLE h_position : INTEGER;
		VARIABLE v_position : INTEGER;
	BEGIN
		IF rising_edge(pixel_clk) THEN
            h_position := TO_INTEGER(h_cnt);
            v_position := TO_INTEGER(v_cnt);
            -- Generate Horizontal Timing Signals for Video Signal
            -- Total horizontal line width = H + H_FP + H_SYNC + H_BP
            IF h_position = H + H_FP + H_SYNC + H_BP - 1 THEN
                h_cnt <= (others => '0');
            ELSE
                h_cnt <= h_cnt + 1;
            END IF;
            -- Pull down hsync after front porch
            IF (h_position >= H + H_FP) AND (h_position < H + H_FP + H_SYNC) THEN
                hsync <= '0';
            ELSE
                hsync <= '1';
            END IF;
            -- Generate Vertical Timing Signals
            IF (h_position = H + H_FP + H_SYNC + H_BP - 1) THEN
                IF v_position = V + V_FP + V_SYNC + V_BP - 1 THEN
                    v_cnt <= (others => '0');
                ELSE
                    v_cnt <= v_cnt + 1;
                END IF;
            END IF;
            IF (v_position >= V + V_FP) AND (v_position < V + V_FP + V_SYNC) THEN
                vsync <= '0';
            ELSE
                vsync <= '1';
            END IF;
            -- Determine whether the current pixel is visible
            IF (h_position < H) AND (v_position < V) THEN
                video_on := '1';
            ELSE
                video_on := '0';
            END IF;
            -- Register video and suppress it during blanking periods
            IF video_on = '1' THEN
                red_out <= red_in;
                green_out <= green_in;
                blue_out <= blue_in;
            ELSE
                red_out <= "0000";
                green_out <= "0000";
                blue_out <= "0000";
            END IF;
        END IF;
	END PROCESS;
END Behavioral;
