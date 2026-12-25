with AUnit.Test_Cases;

package Adacache_Config_Lines_Tests is

   type Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   procedure Register_Tests (T : in out Test);

   overriding
   function Name (T : Test) return AUnit.Message_String;

end Adacache_Config_Lines_Tests;
