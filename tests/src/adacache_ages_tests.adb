with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Ages; use Adacache.Ages;

package body Adacache_Ages_Tests is

   use AUnit.Test_Cases.Registration;

   Noon     : constant Moment := 1_766_577_600;  --  2025-12-24 12:00 UTC
   Midnight : constant Moment := Noon + 12 * Hour;

   procedure Test_Age (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Eight : constant Expiry := (At_Midnight => False, Age => 8 * Hour);
   begin
      Assert (not Expired (Eight, Noon, Noon, 0, 0), "at once");
      Assert (not Expired (Eight, Noon, Noon + 8 * Hour - 1, 0, 0), "nearly");
      Assert (Expired (Eight, Noon, Noon + 8 * Hour, 0, 0), "at eight hours");
      Assert (Expired (Eight, Noon, Noon + 9 * Hour, 0, 0), "after them");
   end Test_Age;

   procedure Test_Utc_Midnight (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (not Expired (Default, Noon, Midnight - 1, 0, 0), "a second before");
      Assert (Expired (Default, Noon, Midnight, 0, 0), "at midnight");
      Assert
        (Expired (Default, Midnight - 1, Midnight, 0, 0),
         "a run begun before midnight, a second old");
   end Test_Utc_Midnight;

   procedure Test_Local_Midnight (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      East  : constant Offset := -5 * Hour;
      Local : constant Moment := Midnight + 5 * Hour;
   begin
      Assert
        (not Expired (Default, Midnight, Local - 1, East, East),
         "a second before midnight in the east");
      Assert
        (Expired (Default, Midnight, Local, East, East),
         "at midnight in the east, five in the morning UTC");
      Assert
        (Expired (Default, Midnight - 1, Midnight, East, East),
         "UTC's midnight still counts there");
   end Test_Local_Midnight;

   procedure Test_Clock_Set_Back (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Assert (Expired (Default, Noon, Noon - 1, 0, 0), "by midnight");
      Assert (Expired ((False, Longest), Noon, Noon - 1, 0, 0), "by an age");
   end Test_Clock_Set_Back;

   procedure Test_Stricter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Eight : constant Expiry := (At_Midnight => False, Age => 8 * Hour);
      Both  : constant Expiry := Stricter (Default, Eight);
   begin
      Assert (Stricter (Eight, Default) = Both, "in either order");
      Assert (Expired (Both, Noon, Noon + 8 * Hour, 0, 0), "eight hours");
      Assert (Expired (Both, Midnight - 1, Midnight, 0, 0), "and midnight");
      Assert
        (Stricter ((False, 60), (False, 30)) = (False, 30), "the shorter age");
   end Test_Stricter;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Age'Access, "a pass lives its age, less a second");
      Register_Routine
        (T, Test_Utc_Midnight'Access, "a pass dies at midnight, UTC");
      Register_Routine
        (T,
         Test_Local_Midnight'Access,
         "a pass dies at the local midnight too");
      Register_Routine
        (T, Test_Clock_Set_Back'Access, "a pass from the future is no pass");
      Register_Routine
        (T, Test_Stricter'Access, "of two expiries, both must hold");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Ages");
   end Name;

end Adacache_Ages_Tests;
