with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Shell;       use Adacache.Shell;
with Adacache.Shell.Boxes; use Adacache.Shell.Boxes;
with Scratch;              use Scratch;

package body Adacache_Shell_Boxes_Tests is

   use AUnit.Test_Cases.Registration;

   function Plain return Box
   is ((Working_Dir => +"/w",
        Program     => +"/w/bin/t",
        Command     => ["bin/t", "--all"],
        others      => <>));

   procedure Test_Closed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Words : constant String := Joined (Arguments (Plain));
   begin
      Assert (Has (Words, " --unshare-all "), "no network, no processes");
      Assert (Has (Words, " --clearenv "), "no environment");
      Assert (Has (Words, " --die-with-parent "), "no orphan");
      Assert
        (Has
           (Words,
            " --remount-ro /dev --remount-ro / --chdir /w -- bin/t --all "),
         "nothing can be written, then the command");
   end Test_Closed;

   procedure Test_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : Box := Plain;
   begin
      B.Shown.Append (Bind'(+"/real/a", +"/w/a"));
      B.Writable.Append (Bind'(+"/tmp/1", +"/w/out"));
      B.Variables.Append ("A=1=2");
      Assert
        (Has
           (Joined (Arguments (B)),
            " --ro-bind /real/a /w/a --bind /tmp/1 /w/out "),
         "in that order");
      Assert (Has (Joined (Arguments (B)), " --setenv A 1=2 "), "a variable");
   end Test_Order;

   procedure Test_Overlap (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Overlap ("/a/b", "/a/b"), "the same");
      Assert (Overlap ("/a", "/a/b"), "the first holds the second");
      Assert (Overlap ("/a/b", "/a"), "the second holds the first");
      Assert (not Overlap ("/a/b", "/a/bc"), "a longer name");
      Assert (Overlap ("/", "/a"), "the root holds all");
   end Test_Overlap;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T,
         Test_Closed'Access,
         "the box begins with nothing, and ends read-only");
      Register_Routine
        (T,
         Test_Order'Access,
         "folders to write in come after what is only read");
      Register_Routine
        (T, Test_Overlap'Access, "paths overlap when one holds the other");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Shell.Boxes");
   end Name;

end Adacache_Shell_Boxes_Tests;
