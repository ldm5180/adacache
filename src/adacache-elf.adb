package body Adacache.Elf
  with SPARK_Mode
is

   Magic : constant String :=
     Character'Val (16#7F#)
     & "ELF"
     & Character'Val (2)   --  64 bits
     & Character'Val (1);  --  little-endian

   --  Bytes past the start of the header, and of a program table's entry.
   Table_Offset_At : constant := 32;
   Entry_Size_At   : constant := 54;
   Count_At        : constant := 56;
   Offset_At       : constant := 8;
   Size_At         : constant := 32;

   Interpreter_Kind : constant := 3;

   subtype Small is Long_Long_Integer range 0 .. 2**56 - 1;

   ------------
   -- Number --
   ------------

   --  The little-endian number in Text, which is short enough to hold.
   function Number (Text : String) return Small with Pre => Text'Length <= 7 is
      --  What a number of so many bytes is below.
      Limit : constant array (0 .. 7) of Long_Long_Integer :=
        [1, 2**8, 2**16, 2**24, 2**32, 2**40, 2**48, 2**56];
      Value : Small := 0;
   begin
      for I in reverse Text'Range loop
         pragma Loop_Invariant (Value < Limit (Text'Last - I));
         Value := Value * 2**8 + Character'Pos (Text (I));
      end loop;
      return Value;
   end Number;

   -------------------
   -- Program_Table --
   -------------------

   function Program_Table (Head : Head_Text) return Table_Place is
      Offset : constant Small :=
        Number (Head (Table_Offset_At + 1 .. Table_Offset_At + 7));
      Size   : constant Small :=
        Number (Head (Entry_Size_At + 1 .. Entry_Size_At + 2));
      Count  : constant Small := Number (Head (Count_At + 1 .. Count_At + 2));
   begin
      if Head (1 .. Magic'Length) /= Magic
        or else Head (Table_Offset_At + 8) /= ASCII.NUL
        or else Offset > File_Offset'Last
        or else Size /= Entry_Size
        or else Count > Max_Entries
      then
         return (others => <>);
      end if;
      return (Ok => True, Offset => Offset, Count => Natural (Count));
   end Program_Table;

   -----------------
   -- Interpreter --
   -----------------

   function Interpreter (Table : String) return Interpreter_Place is
      Start        : Natural;
      Offset, Size : Small;
   begin
      for I in 0 .. Table'Length / Entry_Size - 1 loop
         Start := I * Entry_Size;
         if Number (Table (Start + 1 .. Start + 4)) = Interpreter_Kind then
            Offset :=
              Number (Table (Start + Offset_At + 1 .. Start + Offset_At + 7));
            Size :=
              Number (Table (Start + Size_At + 1 .. Start + Size_At + 7));
            if Offset > File_Offset'Last or else Size not in 2 .. Max_Path then
               return (others => <>);
            end if;
            return (True, True, Offset, Natural (Size));
         end if;
      end loop;
      return (Ok => True, others => <>);
   end Interpreter;

end Adacache.Elf;
