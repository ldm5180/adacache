--  As much of an ELF file as says which dynamic loader it asks for: a 64-bit
--  little-endian header, and the program table's interpreter entry.

package Adacache.Elf
  with Pure, SPARK_Mode
is

   Head_Size  : constant := 64;
   Entry_Size : constant := 56;

   --  No linker makes nearly as many entries, nor a path as long.
   Max_Entries : constant := 256;
   Max_Path    : constant := 4_096;

   subtype Head_Text is String (1 .. Head_Size);

   subtype File_Offset is Long_Long_Integer range 0 .. 2**40;

   type Table_Place is record
      Ok     : Boolean := False;
      Offset : File_Offset := 0;
      Count  : Natural range 0 .. Max_Entries := 0;
   end record;

   --  Where the program table is.  Not Ok for any other kind of file.
   function Program_Table (Head : Head_Text) return Table_Place;

   --  Not Dynamic: the program is static, and loads nothing.
   type Interpreter_Place is record
      Ok      : Boolean := False;
      Dynamic : Boolean := False;
      Offset  : File_Offset := 0;
      Length  : Natural range 0 .. Max_Path := 0;
   end record;

   --  Where the loader's path is, a NUL at its end, by the whole Table.
   function Interpreter (Table : String) return Interpreter_Place
   with
     Pre =>
       Table'First = 1
       and then Table'Length <= Max_Entries * Entry_Size
       and then Table'Length mod Entry_Size = 0;

end Adacache.Elf;
