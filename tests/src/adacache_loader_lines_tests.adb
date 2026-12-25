with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Loader_Lines; use Adacache.Loader_Lines;

package body Adacache_Loader_Lines_Tests is

   use AUnit.Test_Cases.Registration;

   Tab : constant Character := ASCII.HT;

   procedure Expect (Line, Path : String) is
      Found : constant Line_Found := Read (Line);
   begin
      Assert (Found.Kind = Library, Line & " is a library");
      Assert (Line (Found.First .. Found.Last) = Path, "at " & Path);
   end Expect;

   procedure Test_Libraries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Expect
        (Tab & "libc.so.6 => /lib/x86_64-linux-gnu/libc.so.6 (0x00007f)",
         "/lib/x86_64-linux-gnu/libc.so.6");
      Expect
        (Tab & "/lib64/ld-linux-x86-64.so.2 (0x00007f)",
         "/lib64/ld-linux-x86-64.so.2");
      Expect
        (Tab & "liba.so => /a dir (0x1)/liba.so (0x00007f)",
         "/a dir (0x1)/liba.so");
   end Test_Libraries;

   procedure Test_Others (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (Read (Tab & "linux-vdso.so.1 (0x00007f)").Kind = Kernel_Own, "vdso");
      Assert
        (Read (Tab & " (0x00007fe3634b4000)").Kind = Kernel_Own,
         "the vdso of a kernel that gives it no name");
      Assert
        (Read (Tab & "  (0x00007fe3634b4000)").Kind = Strange,
         "a name that is a blank is not none");
      Assert (Read (Tab & "liba.so => not found").Kind = Missing, "missing");
      Assert
        (Read (Tab & "statically linked").Kind = Kernel_Own,
         "a static program needs none");
   end Test_Others;

   procedure Test_Strange (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Read ("").Kind = Strange, "none");
      Assert (Read ("error while loading").Kind = Strange, "a message");
      Assert (Read (Tab & "liba.so => /a/liba.so").Kind = Strange, "cut");
      Assert (Read (Tab & "liba.so (0x1)").Kind = Strange, "no path");
      Assert (Read (Tab & "liba.so => a/liba.so (0x1)").Kind = Strange, "rel");
   end Test_Strange;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Libraries'Access, "a line names the library's file");
      Register_Routine
        (T,
         Test_Others'Access,
         "the kernel's own needs no file; a missing one is missing");
      Register_Routine (T, Test_Strange'Access, "any other line is strange");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Loader_Lines");
   end Name;

end Adacache_Loader_Lines_Tests;
