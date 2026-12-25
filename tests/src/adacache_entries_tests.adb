with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Entries; use Adacache.Entries;
with Adacache.Records; use Adacache.Records;

package body Adacache_Entries_Tests is

   use AUnit.Test_Cases.Registration;

   Key : constant String (1 .. 64) := [others => 'a'];
   Sum : constant String (1 .. 64) := [others => 'b'];

   function Made (Name, Key, Started, Took : String) return String
   is (Image (Format, Current)
       & Image (Command_Name, Name)
       & Image (Entry_Key, Key)
       & Image (Start_Time, Started)
       & Image (Duration_Ms, Took)
       & Image (Output_Text, "out")
       & Image (Error_Text, ""));

   End_Text : constant String := Image (Checksum, Sum);

   Body_Text : constant String :=
     Head ("tests", Key, 1_766_600_000, 1_234, "out", "");

   Whole : constant String := Body_Text & End_Text;

   procedure Test_Read_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text : constant String := Whole;
      E    : constant Layout := Parse (Text);
   begin
      Assert (E.Ok, "it reads");
      Assert (Text (E.Name.First .. E.Name.Last) = "tests", "the name");
      Assert (Text (E.Key.First .. E.Key.Last) = Key, "the key");
      Assert (E.Started = 1_766_600_000, "the start");
      Assert (E.Took = 1_234, "the time it took");
      Assert (Text (E.Output.First .. E.Output.Last) = "out", "the output");
      Assert (E.Errors.Last = E.Errors.First - 1, "no error output");
      Assert (Text (E.Check.First .. E.Check.Last) = Sum, "the checksum");
      Assert (Text (1 .. E.Covered) = Body_Text, "what the checksum covers");
   end Test_Read_Back;

   procedure Test_Cut (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text : constant String := Whole;
   begin
      for Cut in 0 .. Text'Last - 1 loop
         Assert (not Parse (Text (1 .. Cut)).Ok, "cut to" & Cut'Image);
      end loop;
   end Test_Cut;

   procedure Test_Longer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (not Parse (Whole & "x").Ok, "a letter more");
      Assert (not Parse (Whole & Image (Checksum, Sum)).Ok, "a record more");
   end Test_Longer;

   procedure Test_Other_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (not Parse
               (Image (Format, "0")
                & Whole (Image (Format, Current)'Length + 1 .. Whole'Last))
               .Ok,
         "format 0");
   end Test_Other_Format;

   procedure Test_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (not Parse
               (Image (Format, Current)
                & Image (Entry_Key, Key)
                & Image (Command_Name, "tests")
                & Image (Checksum, Sum))
               .Ok,
         "the key before the name");
   end Test_Order;

   procedure Test_Bad_Parts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (not Parse (Made ("a b", Key, "1", "2") & End_Text).Ok, "name");
      Assert (not Parse (Made ("a", "k", "1", "2") & End_Text).Ok, "key");
      Assert (not Parse (Made ("a", Key, "x", "2") & End_Text).Ok, "start");
      Assert (not Parse (Made ("a", Key, "1", "") & End_Text).Ok, "took");
      Assert
        (not Parse (Made ("a", Key, "1", "2") & Image (Checksum, "no")).Ok,
         "checksum");
   end Test_Bad_Parts;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Read_Back'Access, "an entry reads back as it was written");
      Register_Routine
        (T, Test_Cut'Access, "an entry cut anywhere is refused");
      Register_Routine
        (T, Test_Longer'Access, "an entry with more after it is refused");
      Register_Routine
        (T, Test_Other_Format'Access, "an entry of another format is refused");
      Register_Routine
        (T, Test_Order'Access, "records out of order are refused");
      Register_Routine
        (T,
         Test_Bad_Parts'Access,
         "a name, key, number or checksum that is none is refused");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Entries");
   end Name;

end Adacache_Entries_Tests;
