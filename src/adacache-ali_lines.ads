--  One line of the .ali file GNAT writes beside an object: whether it names
--  a source the compile read.

package Adacache.Ali_Lines
  with Pure, SPARK_Mode
is

   type Line_Kind is
     (Dependency,    --  a source: its name and the time it was last written
      Added_Switch,  --  a switch adacache adds, which the .ali repeats
      Other,         --  a line of no concern here
      Strange);      --  a source's line that does not read

   Stamp_Length : constant := 14;  --  YYYYMMDDHHMMSS, UTC

   Max_Line : constant := 2**24;

   type Line_Found is record
      Kind  : Line_Kind := Strange;
      First : Positive := 1;  --  the name, Line (First .. Last)
      Last  : Natural := 0;
      Stamp : Positive := 1;  --  where the time starts
   end record;

   --  The switch that has the compiler write a folder as another.
   Map_Switch : constant String := "-ffile-prefix-map=";

   --  The switch that has it leave its command line out of the object, where
   --  gprbuild's temporary files would make every build's another.
   Quiet_Switch : constant String := "-gno-record-gcc-switches";

   --  A source is named by its file's name, a file of pragmas by its whole
   --  path, from "/", or from "@", a root, where adacache has put one.
   function Read (Line : String) return Line_Found
   with
     Pre  => Line'First = 1 and then Line'Last in 0 .. Max_Line,
     Post =>
       (if Read'Result.Kind = Dependency
        then
          Read'Result.First in Line'Range
          and then Read'Result.Last in Read'Result.First .. Line'Last
          and then Read'Result.Stamp in Line'Range
          and then Read'Result.Stamp <= Line'Last - Stamp_Length
          and then (for all I in
                      Read'Result.Stamp
                      .. Read'Result.Stamp + Stamp_Length - 1 =>
                      Line (I) in '0' .. '9'));

end Adacache.Ali_Lines;
