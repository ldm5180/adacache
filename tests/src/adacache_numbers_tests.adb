with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Numbers; use Adacache.Numbers;

package body Adacache_Numbers_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Expect (Text : String; Wanted : Count) is
      Value : Count;
      Ok    : Boolean;
   begin
      Read (Text, Value, Ok);
      Assert (Ok, Text & " reads");
      Assert (Value = Wanted, Text & " reads as itself");
   end Expect;

   procedure Refuse (Text : String) is
      Value : Count;
      Ok    : Boolean;
   begin
      Read (Text, Value, Ok);
      Assert (not Ok, "'" & Text & "' is refused");
      Assert (Value = 0, "a refused number is zero");
   end Refuse;

   procedure Test_Read (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Expect ("0", 0);
      Expect ("7", 7);
      Expect ("1766600000", 1_766_600_000);
      Expect ("999999999999999", 999_999_999_999_999);
      Refuse ("");
      Refuse ("-1");
      Refuse ("+1");
      Refuse (" 1");
      Refuse ("1 ");
      Refuse ("01");
      Refuse ("1e3");
      Refuse ("1_000");
      Refuse ("9999999999999999");
   end Test_Read;

   procedure Test_Slice (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text  : constant String := "ab42cd";
      Value : Count;
      Ok    : Boolean;
   begin
      Read (Text (3 .. 4), Value, Ok);
      Assert (Ok and then Value = 42, "the slice reads 42");
   end Test_Slice;

   procedure Test_Image (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Image (0) = "0", "zero");
      Assert (Image (1_766_600_000) = "1766600000", "no leading blank");
   end Test_Image;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Read'Access, "digits read, and nothing else does");
      Register_Routine
        (T, Test_Slice'Access, "a slice reads whatever its bounds");
      Register_Routine (T, Test_Image'Access, "an image reads back");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Numbers");
   end Name;

end Adacache_Numbers_Tests;
