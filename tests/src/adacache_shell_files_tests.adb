with AUnit.Assertions; use AUnit.Assertions;

with Ada.Directories;

with Adacache.Shell;       use Adacache.Shell;
with Adacache.Shell.Files; use Adacache.Shell.Files;
with Scratch;              use Scratch;

package body Adacache_Shell_Files_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Test_Look (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Fresh;
   begin
      Put (Top & "/file", "abc", Mode => 8#640#);
      Link (Top & "/link", "file");
      Assert (Look (Top).Kind = Folder, "a folder");
      Assert (Look (Top & "/file").Kind = Ordinary, "a file");
      Assert (Look (Top & "/file").Mode = 8#640#, "its mode");
      Assert (Look (Top & "/file").Size = 3, "its size");
      Assert (Look (Top & "/link").Kind = Link, "a link");
      Assert (Target (Top & "/link") = "file", "where it leads");
      Assert (Look (Top & "/none").Kind = Missing, "nothing");
      Assert (Look ("/dev/null").Kind = Other, "a device");
      Assert (Look ("a" & ASCII.NUL).Kind = Missing, "no such name");
   end Test_Look;

   procedure Test_Stamp (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top    : constant String := Fresh;
      Before : Status;
   begin
      Put (Top & "/file", "abc", 8#600#);
      Before := Look (Top & "/file");
      Assert (Stamp (Look (Top & "/file")) = Stamp (Before), "left alone");
      Put_Keeping_Time (Top & "/file", "abd");
      Assert (Look (Top & "/file").Size = Before.Size, "the same size");
      Assert (Stamp (Look (Top & "/file")) /= Stamp (Before), "edited");
   end Test_Stamp;

   procedure Test_Digest (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Fresh;
      Hex : Digest_Text;
      Ok  : Boolean;
   begin
      Put (Top & "/file", "abc", 8#600#);
      Digest (Top & "/file", Hex, Ok);
      Assert (Ok, "it reads");
      Assert
        (Hex
         = "ba7816bf8f01cfea414140de5dae2223"
           & "b00361a396177a9cb410ff61f20015ad",
         "the standard's own example");
      Digest (Top & "/none", Hex, Ok);
      Assert (not Ok, "no file");
      Digest (Top, Hex, Ok);
      Assert (not Ok, "a folder");
      Put (Top & "/shut", "abc", 8#000#);
      Digest (Top & "/shut", Hex, Ok);
      Assert (not Ok, "a file that may not be read");
   end Test_Digest;

   procedure Test_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top   : constant String := Fresh;
      Names : Word_List;
      Ok    : Boolean;
   begin
      Put (Top & "/b", "", 8#600#);
      Put (Top & "/.a", "", 8#600#);
      Put (Top & "/c d" & ASCII.LF, "", 8#600#);
      Names_In (Top, Names, Ok);
      Assert (Ok and then Natural (Names.Length) = 3, "three");
      Assert (Names (1) = ".a" and then Names (2) = "b", "in order");
      Assert (Names (3) = "c d" & ASCII.LF, "a new line in a name");
      Names_In (Top & "/none", Names, Ok);
      Assert (not Ok, "no folder");
   end Test_Names;

   procedure Test_Remove (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Fresh;
      Ok  : Boolean;
   begin
      Ada.Directories.Create_Path (Top & "/kept/deep");
      Put (Top & "/kept/deep/file", "x", 8#600#);
      Ada.Directories.Create_Path (Top & "/gone/deep");
      Put (Top & "/gone/deep/file", "x", 8#400#);
      Link (Top & "/gone/link", "../kept");
      Link (Top & "/gone/deep/up", Top & "/kept/deep/file");
      Remove_Tree (Top & "/gone", Ok);
      Assert (Ok, "removed");
      Assert (Look (Top & "/gone").Kind = Missing, "gone");
      Assert (Look (Top & "/kept/deep/file").Kind = Ordinary, "kept");
   end Test_Remove;

   procedure Test_Replace (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top  : constant String := Fresh;
      Text : Text_Access;
      Ok   : Boolean;
   begin
      Put (Top & "/file", "old", 8#600#);
      Replace (Top & "/file", "new text", Ok);
      Assert (Ok, "replaced");
      Read_Whole (Top & "/file", 100, Text, Ok);
      Assert (Ok and then Text.all = "new text", "it says the new");
      Free (Text);
      Read_Whole (Top & "/file", 7, Text, Ok);
      Assert (not Ok and then Text = null, "over the limit is refused");
      Assert (Look (Top & "/file").Mode = 8#600#, "its owner's alone");
      Replace (Top & "/none/file", "x", Ok);
      Assert (not Ok, "no folder to put it in");
   end Test_Replace;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T,
         Test_Look'Access,
         "what a path is, by itself, never what a link leads to");
      Register_Routine
        (T,
         Test_Stamp'Access,
         "an edit shows in the stamp, though its size and time do not");
      Register_Routine
        (T, Test_Digest'Access, "a file's digest is SHA-256 of its bytes");
      Register_Routine
        (T,
         Test_Names'Access,
         "a folder's names come sorted, hidden and odd ones too");
      Register_Routine
        (T,
         Test_Remove'Access,
         "a tree goes, and what its links lead to stays");
      Register_Routine
        (T, Test_Replace'Access, "a new text takes a file's place whole");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Shell.Files");
   end Name;

end Adacache_Shell_Files_Tests;
