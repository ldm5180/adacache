with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Elf; use Adacache.Elf;

package body Adacache_Elf_Tests is

   use AUnit.Test_Cases.Registration;

   function Little (Value, Bytes : Natural) return String is
      Rest : Natural := Value;
   begin
      return Text : String (1 .. Bytes) do
         for C of Text loop
            C := Character'Val (Rest mod 256);
            Rest := Rest / 256;
         end loop;
      end return;
   end Little;

   function Header (Offset, Entry_Size, N : Natural) return Head_Text
   is (Character'Val (16#7F#)
       & "ELF"
       & Character'Val (2)
       & Character'Val (1)
       & String'(7 .. 32 => ASCII.NUL)
       & Little (Offset, 8)
       & String'(41 .. 54 => ASCII.NUL)
       & Little (Entry_Size, 2)
       & Little (N, 2)
       & String'(59 .. 64 => ASCII.NUL));

   function Segment (Kind, Offset, Size : Natural) return String
   is (Little (Kind, 4)
       & Little (0, 4)
       & Little (Offset, 8)
       & String'(1 .. 16 => ASCII.NUL)
       & Little (Size, 8)
       & String'(1 .. 16 => ASCII.NUL));

   procedure Test_Table (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Where : Table_Place;
   begin
      Where := Program_Table (Header (Offset => 64, Entry_Size => 56, N => 3));
      Assert (Where.Ok, "it reads");
      Assert (Where.Offset = 64 and then Where.Count = 3, "three at 64");
   end Test_Table;

   procedure Test_Refused (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Good : constant Head_Text := Header (64, 56, 3);

      procedure Refuse (At_Byte : Positive; C : Character; Why : String) is
         Bad : Head_Text := Good;
      begin
         Bad (At_Byte) := C;
         Assert (not Program_Table (Bad).Ok, Why);
      end Refuse;
   begin
      Refuse (1, '#', "no magic");
      Refuse (5, Character'Val (1), "32 bits");
      Refuse (6, Character'Val (2), "big-endian");
      Refuse (55, Character'Val (32), "another entry size");
      Refuse (39, Character'Val (1), "a table past any file's end");
      Refuse (58, Character'Val (255), "too many entries");
   end Test_Refused;

   procedure Test_Interpreter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Found : Interpreter_Place;
   begin
      Found := Interpreter (Segment (1, 0, 9) & Segment (3, 792, 28));
      Assert (Found.Ok and then Found.Dynamic, "it has one");
      Assert (Found.Offset = 792 and then Found.Length = 28, "28 at 792");
      Found := Interpreter (Segment (1, 0, 9) & Segment (2, 5, 5));
      Assert (Found.Ok and then not Found.Dynamic, "a static program");
      Found := Interpreter (Segment (3, 792, 0));
      Assert (not Found.Ok, "an empty path");
      Found := Interpreter (Segment (3, 792, 5_000));
      Assert (not Found.Ok, "a path too long");
   end Test_Interpreter;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Table'Access, "the header says where the program table is");
      Register_Routine
        (T,
         Test_Refused'Access,
         "anything but a 64-bit little-endian program is refused");
      Register_Routine
        (T,
         Test_Interpreter'Access,
         "the table's interpreter entry says where its path is");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Elf");
   end Name;

end Adacache_Elf_Tests;
