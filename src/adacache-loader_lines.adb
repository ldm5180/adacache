package body Adacache.Loader_Lines
  with SPARK_Mode
is

   Tab     : constant Character := ASCII.HT;
   Arrow   : constant String := " => ";
   Address : constant String := " (0x";
   Vdso    : constant String := Tab & "linux-";

   --  Some kernels give theirs no name.  A file always has one.
   Unnamed : constant String := Tab & Address;

   function Starts (Line, Start : String) return Boolean
   is (Line'Length >= Start'Length
       and then Line (Line'First .. Line'First + (Start'Length - 1)) = Start)
   with Pre => Line'First = 1 and then Start'First = 1;

   -----------
   -- After --
   -----------

   --  Just past the first Mark in Line, or past the tab when there is none.
   function After (Line, Mark : String) return Positive
   with
     Pre  =>
       Line'First = 1
       and then Line'Last in 1 .. 2**16
       and then Mark'First = 1
       and then Mark'Last in 1 .. 100,
     Post => After'Result in 2 .. Line'Last + 1
   is
   begin
      for I in 1 .. Line'Last - Mark'Last + 1 loop
         if Line (I .. I + Mark'Last - 1) = Mark then
            return I + Mark'Last;
         end if;
      end loop;
      return 2;
   end After;

   ------------
   -- Before --
   ------------

   --  Just before the last Mark in Line, zero when there is none.
   function Before (Line, Mark : String) return Natural
   with
     Pre  =>
       Line'First = 1
       and then Line'Last in 1 .. 2**16
       and then Mark'First = 1
       and then Mark'Last in 1 .. 100,
     Post => Before'Result <= Line'Last
   is
   begin
      for I in reverse 1 .. Line'Last - Mark'Last + 1 loop
         if Line (I .. I + Mark'Last - 1) = Mark then
            return I - 1;
         end if;
      end loop;
      return 0;
   end Before;

   ----------
   -- Read --
   ----------

   function Read (Line : String) return Line_Found is
      First : Positive;
      Last  : Natural;
   begin
      if not Starts (Line, [1 => Tab]) then
         return (others => <>);
      elsif Starts (Line, Vdso)
        or else Starts (Line, Unnamed)
        or else Line = Tab & "statically linked"
      then
         return (Kind => Kernel_Own, others => <>);
      end if;
      First := After (Line, Arrow);
      if Line (First .. Line'Last) = "not found" then
         return (Kind => Missing, others => <>);
      end if;
      Last := Before (Line, Address);
      if First > Last or else Line (First) /= '/' then
         return (others => <>);
      end if;
      return (Library, First, Last);
   end Read;

end Adacache.Loader_Lines;
