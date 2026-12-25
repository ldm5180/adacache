package body Adacache_Suite is

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
   begin
      return AUnit.Test_Suites.New_Suite;
   end Suite;

end Adacache_Suite;
