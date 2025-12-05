--------------------------------------------------------------------
-- BIBLIOTECAS PARA TODO O ARQUIVO (OBRIGATÓRIO NO QUARTUS 13)
--------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--------------------------------------------------------------------
-- MÓDULO 1: Divisor de clock
--------------------------------------------------------------------
entity clk_divider is
  generic(
    CLK_FREQ : natural := 50_000_000;
    MUX_FREQ : natural := 1000
  );
  port(
    clk_in   : in  std_logic;
    rst      : in  std_logic;
    tick_1s  : out std_logic;
    mux_clk  : out std_logic
  );
end entity;

architecture rtl of clk_divider is
  constant DIV_1S  : natural := CLK_FREQ;
  constant DIV_MUX : natural := CLK_FREQ / MUX_FREQ;

  signal cnt_1s  : unsigned(31 downto 0) := (others => '0');
  signal cnt_mux : unsigned(31 downto 0) := (others => '0');
  signal tick_s  : std_logic := '0';
  signal mclk    : std_logic := '0';
begin
  process(clk_in, rst)
  begin
    if rst = '1' then
      cnt_1s  <= (others => '0');
      cnt_mux <= (others => '0');
      tick_s  <= '0';
      mclk    <= '0';

    elsif rising_edge(clk_in) then

      if cnt_1s = DIV_1S - 1 then
        cnt_1s <= (others => '0');
        tick_s <= '1';
      else
        cnt_1s <= cnt_1s + 1;
        tick_s <= '0';
      end if;

      if cnt_mux = (DIV_MUX/2) - 1 then
        mclk <= not mclk;
        cnt_mux <= (others => '0');
      else
        cnt_mux <= cnt_mux + 1;
      end if;

    end if;
  end process;

  tick_1s <= tick_s;
  mux_clk <= mclk;
end architecture;

--------------------------------------------------------------------
-- MÓDULO 2: Núcleo do relógio 24h
--------------------------------------------------------------------
entity clock_core is
  port(
    clk_1s : in  std_logic;
    rst    : in  std_logic;
    sec_o  : out unsigned(5 downto 0);
    min_o  : out unsigned(5 downto 0);
    hour_o : out unsigned(4 downto 0)
  );
end entity;

architecture rtl of clock_core is
  signal sec  : unsigned(5 downto 0) := (others => '0');
  signal minv : unsigned(5 downto 0) := (others => '0');
  signal hour : unsigned(4 downto 0) := (others => '0');
begin
  process(clk_1s, rst)
  begin
    if rst = '1' then
      sec  <= (others => '0');
      minv <= (others => '0');
      hour <= (others => '0');

    elsif rising_edge(clk_1s) then

      if sec = 59 then
        sec <= (others => '0');

        if minv = 59 then
          minv <= (others => '0');

          if hour = 23 then
            hour <= (others => '0');
          else
            hour <= hour + 1;
          end if;

        else
          minv <= minv + 1;
        end if;

      else
        sec <= sec + 1;
      end if;

    end if;
  end process;

  sec_o  <= sec;
  min_o  <= minv;
  hour_o <= hour;
end architecture;

--------------------------------------------------------------------
-- MÓDULO 3: Conversão de números para dígitos BCD (00–99)
--------------------------------------------------------------------
entity to_digits is
  port(
    value : in  unsigned(7 downto 0);
    high  : out unsigned(3 downto 0);
    low   : out unsigned(3 downto 0)
  );
end entity;

architecture rtl of to_digits is
begin
  process(value)
    variable hi, lo : integer;
  begin
    hi := to_integer(value) / 10;
    lo := to_integer(value) mod 10;

    high <= to_unsigned(hi, 4);
    low  <= to_unsigned(lo, 4);
  end process;
end architecture;

--------------------------------------------------------------------
-- MÓDULO 4: Decoder de 7 segmentos
--------------------------------------------------------------------
entity seven_seg is
  port(
    digit : in  unsigned(3 downto 0);
    seg   : out std_logic_vector(6 downto 0)
  );
end entity;

architecture rtl of seven_seg is
begin
  process(digit)
  begin
    case digit is
      when "0000" => seg <= "1111110";  
      when "0001" => seg <= "0110000";  
      when "0010" => seg <= "1101101";  
      when "0011" => seg <= "1111001";  
      when "0100" => seg <= "0110011";  
      when "0101" => seg <= "1011011";  
      when "0110" => seg <= "1011111";  
      when "0111" => seg <= "1110000";  
      when "1000" => seg <= "1111111";  
      when "1001" => seg <= "1111011";  
      when others => seg <= "0000000";  
    end case;
  end process;
end architecture;

--------------------------------------------------------------------
-- MÓDULO 5: Top-Level — digital_clock_top (CORRIGIDO)
--------------------------------------------------------------------

entity digital_clock_top is
  generic(
    CLK_FREQ : natural := 50_000_000;
    MUX_FREQ : natural := 1000
  );
  port(
    clk : in  std_logic;
    rst : in  std_logic;
    seg : out std_logic_vector(6 downto 0);
    dp  : out std_logic;
    an  : out std_logic_vector(5 downto 0)
  );
end entity;

architecture rtl of digital_clock_top is

  signal hour_ext : unsigned(7 downto 0);
  signal min_ext  : unsigned(7 downto 0);
  signal sec_ext  : unsigned(7 downto 0);

  signal tick_1s, mux_clk : std_logic;

  signal sec  : unsigned(5 downto 0);
  signal minv : unsigned(5 downto 0);
  signal hour : unsigned(4 downto 0);

  signal d5, d4, d3, d2, d1, d0 : unsigned(3 downto 0);

  signal mux_index : integer range 0 to 5 := 0;

begin

  clkdiv : entity work.clk_divider
    generic map(CLK_FREQ => CLK_FREQ, MUX_FREQ => MUX_FREQ)
    port map(clk_in => clk, rst => rst, tick_1s => tick_1s, mux_clk => mux_clk);

  core : entity work.clock_core
    port map(clk_1s => tick_1s, rst => rst, sec_o => sec, min_o => minv, hour_o => hour);

  hour_ext <= resize(hour, 8);
  min_ext  <= resize(minv, 8);
  sec_ext  <= resize(sec, 8);

  hd : entity work.to_digits port map(value => hour_ext, high => d5, low => d4);
  md : entity work.to_digits port map(value => min_ext, high => d3, low => d2);
  sd : entity work.to_digits port map(value => sec_ext, high => d1, low => d0);

  process(mux_clk, rst)
    variable digit_now : unsigned(3 downto 0);
  begin
    if rst = '1' then
      mux_index <= 0;
      seg <= (others => '0');
      an  <= (others => '1');
      dp  <= '0';

    elsif rising_edge(mux_clk) then

      if mux_index = 5 then
        mux_index <= 0;
      else
        mux_index <= mux_index + 1;
      end if;

      case mux_index is
        when 0 => digit_now := d0; an <= "111110";
        when 1 => digit_now := d1; an <= "111101";
        when 2 => digit_now := d2; an <= "111011";
        when 3 => digit_now := d3; an <= "110111";
        when 4 => digit_now := d4; an <= "101111";
        when 5 => digit_now := d5; an <= "011111";
        when others => digit_now := d0; an <= "111110";
      end case;

      case digit_now is
        when "0000" => seg <= "1111110";
        when "0001" => seg <= "0110000";
        when "0010" => seg <= "1101101";
        when "0011" => seg <= "1111001";
        when "0100" => seg <= "0110011";
        when "0101" => seg <= "1011011";
        when "0110" => seg <= "1011111";
        when "0111" => seg <= "1110000";
        when "1000" => seg <= "1111111";
        when "1001" => seg <= "1111011";
        when others => seg <= "0000000";
      end case;

      dp <= '0';
    end if;
  end process;

end architecture;
