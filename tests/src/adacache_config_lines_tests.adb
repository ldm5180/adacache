with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Config_Lines; use Adacache.Config_Lines;

package body Adacache_Config_Lines_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Test_Driver (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Line  : constant String :=
        "      for Driver       (""Ada"") use ""/opt/bin/gcc"";";
      Found : constant Line_Found := Read (Line);
   begin
      Assert (Found.Kind = Ada_Driver, "the Ada compiler");
      Assert (Line (Found.First .. Found.Last) = "/opt/bin/gcc", "its path");
      Assert
        (Read ("for Driver (""Ada"") use ""gcc"";").Kind = Strange,
         "a path that is not whole");
      Assert
        (Read ("for Driver (""Ada"") use ""/gcc""").Kind = Strange,
         "a line that goes on");
      Assert
        (Read ("for Driver (""Ada"") use").Kind = Strange,
         "a path on the next line");
      Assert
        (Read ("for Driver (""C"") use ""/gcc"";").Kind = Other,
         "another language's");
   end Test_Driver;

   procedure Test_Switches (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (Read ("  for Leading_Required_Switches     (""Ada"") use").Kind
         = Ada_Switches,
         "the switches on the next line");
      Assert
        (Read ("for Leading_Required_Switches (""Ada"") use (""-c"");").Kind
         = Strange,
         "the switches on this one");
      Assert
        (Read ("for Leading_Required_Switches (""C"") use").Kind = Other,
         "another language's");
   end Test_Switches;

   procedure Test_Borrowed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Line  : constant String :=
        "   for Driver use Compiler'Driver (""Ada"");";
      Found : constant Line_Found := Read (Line);
   begin
      Assert (Found.Kind = Borrowed_Driver, "the linker is the compiler");
      Assert
        (Line (Found.First .. Found.Last) = "Compiler'Driver (""Ada"")",
         "where");
      Assert (Read ("").Kind = Other, "an empty line");
      Assert (Read ("end Linker;").Kind = Other, "any other line");
   end Test_Borrowed;

   --  The binder has a Driver ("Ada") too.
   procedure Test_Packages (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Read ("   package Compiler is").Kind = Compiler_Package, "one");
      Assert
        (Read ("package Compiler  is ").Kind = Compiler_Package, "blanks");
      Assert (Read ("   package Binder is").Kind = Other_Package, "another");
      Assert (Read ("package Compilers is").Kind = Other_Package, "like it");
      Assert (Read ("end Compiler;").Kind = Other, "its end");
   end Test_Packages;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Driver'Access, "the Ada compiler's line");
      Register_Routine (T, Test_Switches'Access, "its first switches");
      Register_Routine (T, Test_Packages'Access, "whose lines they are");
      Register_Routine (T, Test_Borrowed'Access, "a tool that is the same");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String
   is (AUnit.Format ("Adacache.Config_Lines"));

end Adacache_Config_Lines_Tests;
