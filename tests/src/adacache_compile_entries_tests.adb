with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Compile_Entries; use Adacache.Compile_Entries;
with Adacache.Records;
use Adacache;

package body Adacache_Compile_Entries_Tests is

   use AUnit.Test_Cases.Registration;

   Key   : constant String (1 .. 64) := [others => 'a'];
   Check : constant String (1 .. 64) := [others => 'b'];

   Whole : constant String :=
     Head (Key, "ali", ASCII.NUL & "object")
     & Records.Image (Records.Checksum, Check);

   function Part (S : Span) return String
   is (Whole (S.First .. S.Last));

   procedure Test_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      E : constant Layout := Parse (Whole);
   begin
      Assert (E.Ok, "it reads");
      Assert (Part (E.Key) = Key, "the key");
      Assert (Part (E.Ali) = "ali", "the .ali");
      Assert (Part (E.Object) = ASCII.NUL & "object", "the object");
      Assert (Part (E.Check) = Check, "the checksum");
      Assert
        (Whole (1 .. E.Covered) = Head (Key, "ali", Part (E.Object)),
         "what the checksum covers");
   end Test_Whole;

   procedure Test_Damaged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for Last in 0 .. Whole'Last - 1 loop
         Assert (not Parse (Whole (1 .. Last)).Ok, "cut at" & Last'Image);
      end loop;
      Assert (not Parse (Whole & " ").Ok, "something after it");
      Assert (not Parse (Head ([1 .. 64 => 'A'], "", "") & Whole).Ok, "two");
   end Test_Damaged;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Whole'Access, "what is written reads back");
      Register_Routine (T, Test_Damaged'Access, "anything else does not");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String
   is (AUnit.Format ("Adacache.Compile_Entries"));

end Adacache_Compile_Entries_Tests;
