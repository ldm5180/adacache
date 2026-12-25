package body Adacache.Ali_Lines
  with SPARK_Mode
is

   Tab : constant Character := ASCII.HT;

   Name_First : constant := 3;  --  after "D "

   --  The time of a file that was not there.
   No_Time : constant String (1 .. Stamp_Length) := [others => '0'];

   Mapped_Head : constant String := "A " & Map_Switch;
   Quiet_Line  : constant String := "A " & Quiet_Switch;

   function Starts (Line, Head : String) return Boolean
   is (Line'Length >= Head'Length
       and then Line (Line'First .. Line'First + (Head'Length - 1)) = Head)
   with Pre => Line'First = 1 and then Head'First = 1;

   --  The name is a path from "/" or from "@/".
   function Is_Whole (Line : String) return Boolean
   is (Line (Line'First + 2) = '/'
       or else (Line'Last > Name_First
                and then Line (Line'First + 2 .. Line'First + 3) = "@/"))
   with Pre => Line'First = 1 and then Line'Last in Name_First .. Max_Line;

   ---------------
   -- Read_Name --
   ---------------

   function Is_Blank (C : Character) return Boolean
   is (C in ' ' | Tab);

   --  A source's line: a name, tabs or blanks, the time, a blank.
   function Read_Name (Line : String) return Line_Found
   with
     Pre  => Line'First = 1 and then Line'Last in Name_First .. Max_Line,
     Post =>
       Read_Name'Result.Kind in Dependency | Strange
       and then (if Read_Name'Result.Kind = Dependency
                 then
                   Read_Name'Result.First in Line'Range
                   and then Read_Name'Result.Last
                            in Read_Name'Result.First .. Line'Last
                   and then Read_Name'Result.Stamp in Line'Range
                   and then Read_Name'Result.Stamp <= Line'Last - Stamp_Length
                   and then (for all I in
                               Read_Name'Result.Stamp
                               .. Read_Name'Result.Stamp + Stamp_Length - 1 =>
                               Line (I) in '0' .. '9'))
   is
      Last  : Natural := Name_First - 1;
      Stamp : Positive;
   begin
      while Last < Line'Last and then not Is_Blank (Line (Last + 1)) loop
         pragma Loop_Invariant (Last in Name_First - 1 .. Line'Last - 1);
         pragma Loop_Variant (Increases => Last);
         if Line (Last + 1) = '"'
           or else (Line (Last + 1) = '/' and then not Is_Whole (Line))
         then
            return (others => <>);
         end if;
         Last := Last + 1;
      end loop;
      Stamp := Last + 1;
      while Stamp <= Line'Last and then Is_Blank (Line (Stamp)) loop
         pragma Loop_Invariant (Stamp in Last + 1 .. Line'Last);
         pragma Loop_Variant (Increases => Stamp);
         Stamp := Stamp + 1;
      end loop;
      if Last < Name_First
        or else Stamp > Line'Last - Stamp_Length
        or else Line (Stamp + Stamp_Length) /= ' '
        or else (for some I in Stamp .. Stamp + Stamp_Length - 1 =>
                   Line (I) not in '0' .. '9')
        or else Line (Stamp .. Stamp + Stamp_Length - 1) = No_Time
      then
         return (others => <>);
      end if;
      return (Dependency, Name_First, Last, Stamp);
   end Read_Name;

   ----------
   -- Read --
   ----------

   function Read (Line : String) return Line_Found is
   begin
      if Starts (Line, Mapped_Head) or else Line = Quiet_Line then
         return (Kind => Added_Switch, others => <>);
      elsif not Starts (Line, "D") then
         return (Kind => Other, others => <>);
      elsif Line'Last < Name_First or else Line (2) /= ' ' then
         return (others => <>);
      else
         return Read_Name (Line);
      end if;
   end Read;

end Adacache.Ali_Lines;
