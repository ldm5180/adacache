with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Ali_Lines; use Adacache.Ali_Lines;

package body Adacache_Ali_Lines_Tests is

   use AUnit.Test_Cases.Registration;

   Tab   : constant Character := ASCII.HT;
   Stamp : constant String := "20261225052055";

   procedure Expect (Line, Name : String) is
      Found : constant Line_Found := Read (Line);
   begin
      Assert (Found.Kind = Dependency, Line);
      Assert (Line (Found.First .. Found.Last) = Name, Name);
      Assert
        (Line (Found.Stamp .. Found.Stamp + Stamp_Length - 1) = Stamp,
         "its time");
   end Expect;

   procedure Test_Dependency (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Expect ("D a.ads" & Tab & Tab & Tab & Stamp & " cfe1a161 a%s", "a.ads");
      Expect
        ("D a-longer.adb" & Tab & Stamp & " cfe1a161 a.longer%b",
         "a-longer.adb");
      Expect ("D a.adb" & Tab & Stamp & " cfe1a161", "a.adb");
   end Test_Dependency;

   procedure Test_Strange (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      procedure Refuse (Line : String) is
      begin
         Assert (Read (Line).Kind = Strange, "'" & Line & "'");
      end Refuse;
   begin
      Refuse ("D");
      Refuse ("D ");
      Refuse ("D a.ads");
      Refuse ("D a.ads" & Tab);
      Refuse ("D " & Tab & Stamp & " cfe1a161");
      Refuse ("D a.ads" & Tab & "2026122505205" & " cfe1a161");
      Refuse ("D a.ads" & Tab & "2026122505205x cfe1a161");
      Refuse ("D a.ads" & Tab & Stamp);
      Refuse ("D a.ads" & Tab & Stamp & "0 cfe1a161");
      Refuse ("D a.ads" & Tab & "00000000000000 00000000 a%s");
      Refuse ("D ""a b.ads""" & Tab & Stamp & " cfe1a161");
      Refuse ("D dir/a.ads" & Tab & Stamp & " cfe1a161");
   end Test_Strange;

   procedure Test_Others (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Read ("").Kind = Other, "an empty line");
      Assert (Read ("V ""GNAT Lib v15""").Kind = Other, "the version");
      Assert (Read ("A -g").Kind = Other, "a switch");
      Assert
        (Read ("A -ffile-prefix-map=/top=.").Kind = Mapped_Folder,
         "the switch that adacache adds");
   end Test_Others;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Dependency'Access, "a source and its time");
      Register_Routine
        (T, Test_Strange'Access, "a line that does not read is strange");
      Register_Routine (T, Test_Others'Access, "all other lines");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String
   is (AUnit.Format ("Adacache.Ali_Lines"));

end Adacache_Ali_Lines_Tests;
