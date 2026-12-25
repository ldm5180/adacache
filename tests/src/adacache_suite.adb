with AUnit.Test_Cases;

with Adacache_Ages_Tests;
with Adacache_Ali_Lines_Tests;
with Adacache_Builds_Tests;
with Adacache_Compile_Entries_Tests;
with Adacache_Config_Lines_Tests;
with Adacache_Dates_Tests;
with Adacache_Elf_Tests;
with Adacache_Entries_Tests;
with Adacache_Journal_Tests;
with Adacache_Loader_Lines_Tests;
with Adacache_Names_Tests;
with Adacache_Numbers_Tests;
with Adacache_Records_Tests;
with Adacache_Settings_Tests;
with Adacache_Shell_Boxes_Tests;
with Adacache_Shell_Compiles_Tests;
with Adacache_Shell_Files_Tests;
with Adacache_Shell_Inputs_Tests;
with Adacache_Shell_Options_Tests;
with Adacache_Shell_Processes_Tests;
with Adacache_Shell_Runs_Tests;
with Adacache_Shell_Stores_Tests;
with Adacache_Switches_Tests;
with Adacache_Tool_Tests;
with Adacache_Verdicts_Tests;

package body Adacache_Suite is

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;

      procedure Add (T : AUnit.Test_Cases.Test_Case_Access) is
      begin
         AUnit.Test_Suites.Add_Test (Result, T);
      end Add;
   begin
      Add (new Adacache_Numbers_Tests.Test);
      Add (new Adacache_Names_Tests.Test);
      Add (new Adacache_Records_Tests.Test);
      Add (new Adacache_Ages_Tests.Test);
      Add (new Adacache_Settings_Tests.Test);
      Add (new Adacache_Verdicts_Tests.Test);
      Add (new Adacache_Entries_Tests.Test);
      Add (new Adacache_Elf_Tests.Test);
      Add (new Adacache_Loader_Lines_Tests.Test);
      Add (new Adacache_Journal_Tests.Test);
      Add (new Adacache_Switches_Tests.Test);
      Add (new Adacache_Dates_Tests.Test);
      Add (new Adacache_Ali_Lines_Tests.Test);
      Add (new Adacache_Config_Lines_Tests.Test);
      Add (new Adacache_Compile_Entries_Tests.Test);
      Add (new Adacache_Shell_Files_Tests.Test);
      Add (new Adacache_Shell_Processes_Tests.Test);
      Add (new Adacache_Shell_Boxes_Tests.Test);
      Add (new Adacache_Shell_Inputs_Tests.Test);
      Add (new Adacache_Shell_Options_Tests.Test);
      Add (new Adacache_Shell_Stores_Tests.Test);
      Add (new Adacache_Shell_Runs_Tests.Test);
      Add (new Adacache_Shell_Compiles_Tests.Test);
      Add (new Adacache_Tool_Tests.Test);
      Add (new Adacache_Builds_Tests.Test);
      return Result;
   end Suite;

end Adacache_Suite;
