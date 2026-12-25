--  One line of the configuration project gprconfig writes: the few that say
--  how Ada is compiled.

package Adacache.Config_Lines
  with Pure, SPARK_Mode
is

   type Line_Kind is
     (Ada_Driver,       --  the compiler, its path at Line (First .. Last)
      Ada_Switches,     --  its first switches are on the next line
      Borrowed_Driver,  --  a tool said to be the Ada compiler, the words that
      --  say so at Line (First .. Last)
      Compiler_Package,  --  what follows is how to compile
      Other_Package,     --  what follows is something else, and may have
      --  lines like the first two
      Other,
      Strange);         --  one of the first two, but not as it should be

   Max_Line : constant := 2**16;

   Borrowed : constant String := "Compiler'Driver (""Ada"")";

   type Line_Found is record
      Kind  : Line_Kind := Strange;
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   function Read (Line : String) return Line_Found
   with
     Pre  => Line'First = 1 and then Line'Last in 0 .. Max_Line,
     Post =>
       (if Read'Result.Kind in Ada_Driver | Borrowed_Driver
        then
          Read'Result.First in Line'Range
          and then Read'Result.Last in Read'Result.First .. Line'Last);

end Adacache.Config_Lines;
