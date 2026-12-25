with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Dates; use Adacache.Dates;

package body Adacache_Dates_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Test_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (May_Tell ("Put (GNAT.Source_Info.Compilation_Time);"), "time");
      Assert (May_Tell ("return compilation_date;"), "in small letters");
      Assert (May_Tell ("COMPILATION_ISO_DATE"), "in capitals");
      Assert (May_Tell (" Compilation_Time"), "at the end");
      Assert (not May_Tell (""), "nothing");
      Assert (not May_Tell ("Compilation"), "less than all of it");
      Assert (not May_Tell ("Compilation_Phase"), "another name");
      Assert
        (not May_Tell ("GNAT.Source_Info.Line -- of a compilation, Date"),
         "the line");
   end Test_Named;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Named'Access, "a source that may ask when it is compiled");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String
   is (AUnit.Format ("Adacache.Dates"));

end Adacache_Dates_Tests;
