with AUnit.Assertions; use AUnit.Assertions;

with Ada.Directories;

with Adacache.Shell;        use Adacache.Shell;
with Adacache.Shell.Inputs; use Adacache.Shell.Inputs;
with Scratch;               use Scratch;

package body Adacache_Shell_Inputs_Tests is

   use AUnit.Test_Cases.Registration;

   --  A folder with a program and some data, a new one each time.
   function Tree return String is
      Top : constant String := Fresh;
   begin
      Ada.Directories.Create_Path (Top & "/data/deep");
      Put (Top & "/data/one", "one", 8#644#);
      Put (Top & "/data/deep/two", "two", 8#644#);
      Link (Top & "/data/link", "one");
      Copy_Program ("/bin/true", Top & "/true");
      return Top;
   end Tree;

   function Asked (Top : String) return Request
   is ((Name        => +"tests",
        Working_Dir => +Top,
        Command     => ["./true"],
        Reads       => ["data"],
        others      => <>));

   --  Where the box shows the library Program loads by that name.
   function Loaded (Program, Name : String) return String is
      R : Request := Asked (Tree);
   begin
      R.Command := [Program];
      for B of Gather (R).Box.Shown loop
         if Has (To_String (B.Place), "/" & Name) then
            return To_String (B.Source);
         end if;
      end loop;
      return "";
   end Loaded;

   function Key_Of (R : Request) return String is
      G : constant Gathered := Gather (R);
   begin
      Assert (G.Ok, "gathered: " & To_String (G.Problem));
      return G.Key;
   end Key_Of;

   procedure Test_Same (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Tree;
   begin
      Assert (Key_Of (Asked (Top)) = Key_Of (Asked (Top)), "one key");
      Assert (Key_Of (Asked (Top)) /= Key_Of (Asked (Tree)), "another tree's");
   end Test_Same;

   procedure Test_Files (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Tree;
      R   : constant Request := Asked (Top);
      Was : constant String := Key_Of (R);
   begin
      Put (Top & "/data/one", "onE", 8#644#);
      Assert (Key_Of (R) /= Was, "one byte");
      Put (Top & "/data/one", "one", 8#644#);
      Assert (Key_Of (R) = Was, "and back");
      Put (Top & "/data/deep/new", "", 8#644#);
      Assert (Key_Of (R) /= Was, "a new empty file");
      Ada.Directories.Delete_File (Top & "/data/deep/new");
      Assert (Key_Of (R) = Was, "and gone");
      Ada.Directories.Create_Path (Top & "/data/empty");
      Assert (Key_Of (R) /= Was, "a new empty folder");
      Ada.Directories.Delete_Directory (Top & "/data/empty");
      Ada.Directories.Rename (Top & "/data/one", Top & "/data/uno");
      Assert (Key_Of (R) /= Was, "renamed");
      Ada.Directories.Delete_File (Top & "/data/uno");
      Assert (Key_Of (R) /= Was, "lost");
   end Test_Files;

   procedure Test_Modes_And_Links (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Top : constant String := Tree;
      R   : constant Request := Asked (Top);
      Was : constant String := Key_Of (R);
   begin
      Put (Top & "/data/one", "one", 8#744#);
      Assert (Key_Of (R) /= Was, "the mode");
      Put (Top & "/data/one", "one", 8#644#);
      Assert (Key_Of (R) = Was, "and back");
      Ada.Directories.Delete_File (Top & "/data/link");
      Link (Top & "/data/link", "deep/two");
      Assert (Key_Of (R) /= Was, "the target");
   end Test_Modes_And_Links;

   procedure Test_Program (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Tree;
      R   : constant Request := Asked (Top);
      Was : constant String := Key_Of (R);
   begin
      Append (Top & "/true", "x");
      Assert (Key_Of (R) /= Was, "a byte more");
   end Test_Program;

   procedure Test_Library (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top     : constant String := Tree;
      Library : constant String := Top & "/libc.so.6";
      R       : Request := Asked (Top);
   begin
      R.Variables := ["LD_LIBRARY_PATH"];
      Set_It ("LD_LIBRARY_PATH", Top);
      Copy_Program (Loaded ("/bin/true", "libc.so.6"), Library);
      declare
         Was : constant String := Key_Of (R);
      begin
         Append (Library, "x");
         Assert (Key_Of (R) /= Was, "one byte more in a library");
      end;
      Unset_It ("LD_LIBRARY_PATH");
   end Test_Library;

   procedure Test_Arguments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Tree;
      R   : Request := Asked (Top);
      Was : constant String := Key_Of (R);
   begin
      R.Command := ["./true", "a", "b"];
      Assert (Key_Of (R) /= Was, "two arguments");
      declare
         Two : constant String := Key_Of (R);
      begin
         R.Command := ["./true", "b", "a"];
         Assert (Key_Of (R) /= Two, "their order");
         R.Command := ["./true", "ab"];
         Assert (Key_Of (R) /= Two, "joined");
         R.Command := ["./true", "a", "b", ""];
         Assert (Key_Of (R) /= Two, "an empty one more");
         R.Command := [Top & "/true", "a", "b"];
         Assert (Key_Of (R) /= Two, "the program by another path");
      end;
   end Test_Arguments;

   procedure Test_Variables (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top                  : constant String := Tree;
      R                    : Request := Asked (Top);
      Unset_Key, Empty_Key : Digest_Text;
   begin
      R.Variables := ["ADACACHE_TEST_VARIABLE"];
      Unset_It ("ADACACHE_TEST_VARIABLE");
      Unset_Key := Key_Of (R);
      Set_It ("ADACACHE_TEST_VARIABLE", "");
      Empty_Key := Key_Of (R);
      Set_It ("ADACACHE_TEST_VARIABLE", "x");
      Assert (Unset_Key /= Empty_Key, "unset and empty");
      Assert (Key_Of (R) /= Empty_Key, "empty and set");
      Set_It ("ADACACHE_TEST_OTHER", "1");
      Assert (Key_Of (R) /= Empty_Key, "set");
      declare
         Was : constant String := Key_Of (R);
      begin
         Set_It ("ADACACHE_TEST_OTHER", "2");
         Assert (Key_Of (R) = Was, "one not declared changes nothing");
      end;
   end Test_Variables;

   procedure Test_Declarations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Tree;
      R   : Request := Asked (Top);
      Was : constant String := Key_Of (R);
   begin
      R.Writes := ["out"];
      Assert (Key_Of (R) /= Was, "a folder to write in");
      R := Asked (Top);
      R.Reads := ["data", "data/deep"];
      Assert (Key_Of (R) /= Was, "a path more");
      R := Asked (Top);
      R.Tools := ["/bin/sh"];
      Assert (Key_Of (R) /= Was, "a tool more");
   end Test_Declarations;

   procedure Test_Machine (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      G : constant Gathered := Gather (Asked (Tree));
   begin
      Assert (G.Ok, "gathered");
      for Wanted of
        Word_List'
          ["kernel release",
           "kernel version",
           "processor",
           "processors online",
           "processors allowed",
           "user",
           "limits",
           "/etc/localtime",
           "adacache",
           "sandbox"]
      loop
         Assert
           ((for some I of G.Items => To_String (I.Name) = Wanted),
            Wanted & " is one");
      end loop;
   end Test_Machine;

   procedure Test_Problems (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Tree;

      procedure Expect (R : Request; Says : String) is
         G : constant Gathered := Gather (R);
      begin
         Assert (not G.Ok, Says & " is a problem");
         Assert (Has (To_String (G.Problem), Says), "it says " & Says);
      end Expect;

      R : Request := Asked (Top);
   begin
      R.Reads := ["none"];
      Expect (R, "none");
      R := Asked (Top);
      Put (Top & "/data/shut", "", 8#000#);
      Expect (R, "data/shut");
      Ada.Directories.Delete_File (Top & "/data/shut");
      R.Command := ["./none"];
      Expect (R, "none");
      Put (Top & "/script", "#!/bin/sh", 8#755#);
      R.Command := ["./script"];
      Expect (R, "script");
      R := Asked (Top);
      R.Reads := ["/proc/self/status"];
      Expect (R, "/proc");
      R := Asked (Top);
      R.Writes := ["data/deep"];
      Expect (R, "data/deep");
      R := Asked (Top);
      R.Reads := ["/dev/null"];
      Expect (R, "/dev/null");
   end Test_Problems;

   procedure Test_Edit_Shows (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Tree;
      R   : constant Request := Asked (Top);
      Was : constant Gathered := Gather (R);
   begin
      Assert (Unchanged (Was, Gather (R)), "left alone");
      Put (Top & "/data/one", "onE", 8#644#);
      Assert (not Unchanged (Was, Gather (R)), "edited");
      Put (Top & "/data/one", "one", 8#644#);
      Assert (Gather (R).Key = Was.Key, "put back, the key is the same");
      Assert (not Unchanged (Was, Gather (R)), "but it was touched");
   end Test_Edit_Shows;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Same'Access, "the same inputs are the same key, twice");
      Register_Routine
        (T,
         Test_Files'Access,
         "a changed, new, lost or renamed file is another key");
      Register_Routine
        (T,
         Test_Modes_And_Links'Access,
         "a mode bit or a link's target is another key");
      Register_Routine
        (T, Test_Program'Access, "one byte of the program is another key");
      Register_Routine
        (T, Test_Library'Access, "one byte of a library is another key");
      Register_Routine
        (T,
         Test_Arguments'Access,
         "an argument, its order or its bounds is another key");
      Register_Routine
        (T, Test_Variables'Access, "unset, empty and set are three keys");
      Register_Routine
        (T, Test_Declarations'Access, "what is declared is in the key");
      Register_Routine
        (T,
         Test_Machine'Access,
         "the machine, the zone, the tool and the box are items");
      Register_Routine
        (T,
         Test_Problems'Access,
         "an input that cannot be read is a problem, and named");
      Register_Routine
        (T,
         Test_Edit_Shows'Access,
         "an input edited and put back shows in the stamp");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Shell.Inputs");
   end Name;

end Adacache_Shell_Inputs_Tests;
