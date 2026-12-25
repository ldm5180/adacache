with Ada.Directories;

with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Shell;        use Adacache.Shell;
with Adacache.Shell.Files;  use Adacache.Shell.Files;
with Adacache.Shell.Stores; use Adacache.Shell.Stores;
with Scratch;               use Scratch;

package body Adacache_Shell_Stores_Tests is

   use AUnit.Test_Cases.Registration;

   Key       : constant Digest_Text := [others => 'a'];
   Other_Key : constant Digest_Text := [others => 'b'];

   Pass : constant Kept :=
     (Key     => Key,
      Name    => +"tests",
      Started => 1_000,
      Took    => 5,
      Output  => +"out",
      Errors  => +"");

   function Opened return Store is
   begin
      return S : Store do
         declare
            Ok : Boolean;
         begin
            Open (S, Fresh & "/store", Ok);
            Assert (Ok, "the store opens");
         end;
      end return;
   end Opened;

   procedure Test_Keep (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S     : constant Store := Opened;
      Found : Stored;
      Ok    : Boolean;
   begin
      Assert (not Find (S, Key).Found, "none at first");
      Keep (S, Pass, Ok);
      Assert (Ok, "kept");
      Found := Find (S, Key);
      Assert (Found.Found and then Found.Intact, "found whole");
      Assert (Found.Keys_Equal, "under its own key");
      Assert (Found.Started = 1_000, "when it began");
      Assert (not Find (S, Other_Key).Found, "no other");
      Forget (S, Key);
      Assert (not Find (S, Key).Found, "forgotten");
   end Test_Keep;

   procedure Test_Damage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S    : constant Store := Opened;
      Path : constant String := Entry_Path (S, Key);
      Ok   : Boolean;
   begin
      Keep (S, Pass, Ok);
      declare
         Good : constant String := Text_Of (Path);
         Bad  : String := Good;
      begin
         for I in Good'Range loop
            Bad (I) := Character'Val ((Character'Pos (Bad (I)) + 1) mod 256);
            Put (Path, Bad, 8#600#);
            Assert (Find (S, Key).Found, "there is one");
            Assert (not Find (S, Key).Intact, "damaged at" & I'Image);
            Bad (I) := Good (I);
         end loop;
         Put (Path, Good (1 .. Good'Last - 1), 8#600#);
         Assert (not Find (S, Key).Intact, "cut short");
         Put (Path, "", 8#600#);
         Assert (not Find (S, Key).Intact, "empty");
      end;
   end Test_Damage;

   procedure Test_Moved (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S  : constant Store := Opened;
      Ok : Boolean;
   begin
      Keep (S, Pass, Ok);
      Put (Entry_Path (S, Other_Key), Text_Of (Entry_Path (S, Key)), 8#600#);
      Assert (Find (S, Other_Key).Intact, "it is whole");
      Assert (not Find (S, Other_Key).Keys_Equal, "but another's");
   end Test_Moved;

   procedure Test_Stop (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S  : constant Store := Opened;
      Ok : Boolean;
   begin
      Assert (not Is_Stopped (S, "tests"), "not at first");
      Stop (S, "tests", "why", Ok);
      Assert (Ok and then Is_Stopped (S, "tests"), "stopped");
      Assert (not Is_Stopped (S, "test"), "no other");
      Clear_All (S, Ok);
      Assert (Ok, "cleared");
      Assert (Is_Stopped (S, "tests"), "clearing entries does not lift it");
      Lift (S, "tests", Ok);
      Assert (Ok and then not Is_Stopped (S, "tests"), "lifted");
      Lift (S, "tests", Ok);
      Assert (not Ok, "there was none to lift");
   end Test_Stop;

   procedure Test_Private (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Fresh;
      S   : Store;
      Ok  : Boolean;
   begin
      Open (S, Top & "/a/store", Ok);
      Assert (Ok, "made");
      Assert (Look (Top & "/a/store").Mode = 8#700#, "0700");
      Put (Top & "/plain", "", 8#600#);
      Open (S, Top & "/plain", Ok);
      Assert (not Ok, "a file is no store");
      Open_Up (Top & "/a/store");
      Open (S, Top & "/a/store", Ok);
      Assert (not Ok, "one that others may write to is refused");
      Open (S, "", Ok);
      Assert (not Ok, "nor is nowhere");
   end Test_Private;

   procedure Test_Trim (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S  : constant Store := Opened;
      Ok : Boolean;
   begin
      Keep (S, Pass, Ok);
      Assert (Ok, "one kept");
      Keep (S, (Pass with delta Key => Other_Key), Ok);
      Assert (Ok, "and another");
      Age (Entry_Path (S, Key));
      Trim (S, Limit => Look (Entry_Path (S, Key)).Size + 10);
      Assert (not Find (S, Key).Found, "the older is gone");
      Assert (Find (S, Other_Key).Found, "the newer is not");
      Trim (S, Limit => 0);
      Assert (not Find (S, Other_Key).Found, "nothing fits in nothing");
   end Test_Trim;

   procedure Test_Killed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top   : constant String := Fresh & "/store";
      S     : Store;
      Ok    : Boolean;
      Whole : constant String := "half an ent";
   begin
      Open (S, Top, Ok);
      Assert (Ok, "opens");
      --  No process has so high a number.
      Ada.Directories.Create_Path (Top & "/work/99999999/w0");
      Put (Top & "/work/99999999/out", "x", 8#600#);
      Put (Entry_Path (S, Key) & "-99999999", Whole, 8#600#);
      Open (S, Top, Ok);
      Assert (Ok, "opens again");
      Assert
        (Look (Top & "/work/99999999").Kind = Missing, "its work is swept");
      Assert (not Find (S, Key).Found, "a write never renamed is no entry");
   end Test_Killed;

   procedure Test_Full (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Ok : Boolean;
   begin
      Append ("/dev/full", "x", Ok);
      Assert (not Ok, "a full disk");
   end Test_Full;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Keep'Access, "a pass is found again as it was kept");
      Register_Routine
        (T, Test_Damage'Access, "an entry with any byte changed is damaged");
      Register_Routine
        (T,
         Test_Moved'Access,
         "an entry under another key's name is not that key's");
      Register_Routine
        (T,
         Test_Stop'Access,
         "a stopped name stays stopped until it is cleared");
      Register_Routine
        (T, Test_Private'Access, "the store is its owner's alone");
      Register_Routine
        (T, Test_Trim'Access, "the entries longest unused go first");
      Register_Routine
        (T,
         Test_Killed'Access,
         "what a killed run leaves is swept, or no entry");
      Register_Routine
        (T, Test_Full'Access, "a write that does not all go in fails");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Shell.Stores");
   end Name;

end Adacache_Shell_Stores_Tests;
