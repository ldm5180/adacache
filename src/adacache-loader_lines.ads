--  One line of what the dynamic loader prints for --list: which file it
--  would load for a library a program needs.

package Adacache.Loader_Lines
  with Pure, SPARK_Mode
is

   type Line_Kind is
     (Library,     --  a file, at Line (First .. Last)
      Kernel_Own,  --  no file: the vdso, or a static program
      Missing,     --  a library that was not found
      Strange);    --  anything else

   type Line_Found is record
      Kind  : Line_Kind := Strange;
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   function Read (Line : String) return Line_Found
   with
     Pre  => Line'First = 1 and then Line'Last in 0 .. 2**16,
     Post =>
       (if Read'Result.Kind = Library
        then
          Read'Result.First in Line'Range
          and then Read'Result.Last in Read'Result.First .. Line'Last
          and then Line (Read'Result.First) = '/');

end Adacache.Loader_Lines;
