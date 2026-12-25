with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Names; use Adacache.Names;

package body Adacache_Names_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Test_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Is_Name ("parser-tests"), "letters and a dash");
      Assert (Is_Name ("a.B_9"), "a dot, an underscore, a digit");
      Assert (Is_Name ([1 .. 100 => 'a']), "the longest");
      Assert (not Is_Name (""), "none");
      Assert (not Is_Name ([1 .. 101 => 'a']), "too long");
      Assert (not Is_Name ("a b"), "a blank");
      Assert (not Is_Name ("a/b"), "a slash");
      Assert (not Is_Name ("a" & ASCII.HT), "a tab");
      Assert (not Is_Name ("a" & ASCII.LF), "a new line");
      Assert (not Is_Name (".."), "a dot first");
      Assert (not Is_Name ("-x"), "a dash first");
   end Test_Names;

   procedure Test_Digests (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Is_Digest ([1 .. 64 => 'a']), "64 of them");
      Assert (not Is_Digest ([1 .. 63 => 'a']), "one short");
      Assert (not Is_Digest ([1 .. 65 => 'a']), "one over");
      Assert (not Is_Digest ([1 .. 64 => 'A']), "upper case");
      Assert (not Is_Digest ([1 .. 64 => 'g']), "no such digit");
   end Test_Digests;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Names'Access, "a command's name is a short plain word");
      Register_Routine
        (T,
         Test_Digests'Access,
         "a digest is 64 lower-case hexadecimal digits");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Names");
   end Name;

end Adacache_Names_Tests;
