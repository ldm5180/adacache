package body Adacache.Config_Lines
  with SPARK_Mode
is

   Driver_Words   : constant String := "forDriver(""Ada"")use";
   Switches_Words : constant String :=
     "forLeading_Required_Switches(""Ada"")use";

   Compiler_Words : constant String := "packageCompileris";
   Package_Words  : constant String := "package";

   subtype Line_Text is String
   with
     Predicate => Line_Text'First = 1 and then Line_Text'Last in 0 .. Max_Line;

   --  Past Words at the start of Line, any blanks between them aside, and
   --  past the blanks after; zero when Line starts with anything else.
   function Past (Line : Line_Text; Words : String) return Natural
   with
     Pre  => Words'First = 1 and then Words'Last in 1 .. 100,
     Post => Past'Result <= Line'Last + 1
   is
      Next : Positive := 1;
   begin
      for I in Line'Range loop
         pragma Loop_Invariant (Next in 1 .. Words'Last + 1);
         if Line (I) /= ' ' then
            if Next > Words'Last then
               return I;
            elsif Line (I) /= Words (Next) then
               return 0;
            end if;
            Next := Next + 1;
         end if;
      end loop;
      return (if Next > Words'Last then Line'Last + 1 else 0);
   end Past;

   -----------------
   -- Read_Driver --
   -----------------

   --  From is where the compiler should be: "/path"; and nothing more.
   function Read_Driver (Line : Line_Text; From : Positive) return Line_Found
   with
     Pre  => From <= Line'Last + 1,
     Post =>
       Read_Driver'Result.Kind in Ada_Driver | Strange
       and then (if Read_Driver'Result.Kind = Ada_Driver
                 then
                   Read_Driver'Result.First in Line'Range
                   and then Read_Driver'Result.Last
                            in Read_Driver'Result.First .. Line'Last)
   is
   begin
      if Line'Last - From < 4
        or else Line (From .. From + 1) /= """/"
        or else Line (Line'Last - 1 .. Line'Last) /= """;"
        or else (for some I in From + 1 .. Line'Last - 2 => Line (I) = '"')
      then
         return (others => <>);
      end if;
      return (Ada_Driver, From + 1, Line'Last - 2);
   end Read_Driver;

   ----------
   -- Read --
   ----------

   function Read (Line : String) return Line_Found is
      Driver   : constant Natural := Past (Line, Driver_Words);
      Switches : constant Natural := Past (Line, Switches_Words);
   begin
      if Past (Line, Compiler_Words) = Line'Last + 1 then
         return (Kind => Compiler_Package, others => <>);
      elsif Past (Line, Package_Words) > 0 then
         return (Kind => Other_Package, others => <>);
      elsif Driver > 0 then
         return Read_Driver (Line, Driver);
      elsif Switches > 0 then
         return
           (Kind   =>
              (if Switches = Line'Last + 1 then Ada_Switches else Strange),
            others => <>);
      end if;
      for I in 1 .. Line'Last - Borrowed'Length + 1 loop
         if Line (I .. I + Borrowed'Length - 1) = Borrowed then
            return (Borrowed_Driver, I, I + Borrowed'Length - 1);
         end if;
      end loop;
      return (Kind => Other, others => <>);
   end Read;

end Adacache.Config_Lines;
