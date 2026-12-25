with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Ages;     use Adacache.Ages;
with Adacache.Settings; use Adacache.Settings;

package body Adacache_Settings_Tests is

   use AUnit.Test_Cases.Registration;

   type Word_Access is access constant String;
   type Word_List is array (Positive range <>) of Word_Access;

   function W (Text : String) return Word_Access
   is (new String'(Text));

   Bad_Modes : constant Word_List :=
     [W ("On"), W ("yes"), W ("1"), W ("on "), W ("offf")];

   Bad_Expiries : constant Word_List :=
     [W ("never"),
      W ("Midnight"),
      W ("0h"),
      W ("8"),
      W ("h"),
      W ("-8h"),
      W ("8 h"),
      W ("08h"),
      W ("8hh"),
      W ("8w"),
      W ("3651d"),
      W ("999999999999999d"),
      W ("")];

   Bad_Rechecks : constant Word_List :=
     [W ("0"), W ("-1"), W ("never"), W ("1.5"), W ("9999999999"), W ("")];

   procedure Expect (Text : String; Wanted : Expiry) is
      Value : Expiry;
      Ok    : Boolean;
   begin
      Read_Expiry (Text, Value, Ok);
      Assert (Ok, Text & " reads");
      Assert (Value = Wanted, Text & " reads as it says");
   end Expect;

   procedure Test_Mode (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Mode : Run_Mode;
      Ok   : Boolean;
   begin
      Read_Mode ("", Mode, Ok);
      Assert (Ok and then Mode = Watch, "unset");
      Read_Mode ("off", Mode, Ok);
      Assert (Ok and then Mode = Off, "off");
      Read_Mode ("watch", Mode, Ok);
      Assert (Ok and then Mode = Watch, "watch");
      Read_Mode ("on", Mode, Ok);
      Assert (Ok and then Mode = On, "on");
      for Word of Bad_Modes loop
         Read_Mode (Word.all, Mode, Ok);
         Assert (not Ok, Word.all & " is refused");
         Assert (Mode = Off, "and nothing is served or stored");
      end loop;
   end Test_Mode;

   procedure Test_Expiry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Expect ("midnight", Default);
      Expect ("8h", (False, 8 * Hour));
      Expect ("90m", (False, 90 * 60));
      Expect ("45s", (False, 45));
      Expect ("7d", (False, 7 * 24 * Hour));
      Expect ("3650d", (False, Longest));
   end Test_Expiry;

   procedure Test_Bad_Expiry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for Word of Bad_Expiries loop
         declare
            Value : Expiry;
            Ok    : Boolean;
         begin
            Read_Expiry (Word.all, Value, Ok);
            Assert (not Ok, "'" & Word.all & "' is refused");
         end;
      end loop;
   end Test_Bad_Expiry;

   procedure Test_Recheck (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Value : Recheck_Rate;
      Ok    : Boolean;
   begin
      Read_Recheck ("1", Value, Ok);
      Assert (Ok and then Value = 1, "every hit");
      Read_Recheck ("500", Value, Ok);
      Assert (Ok and then Value = 500, "one in 500");
      for Word of Bad_Rechecks loop
         Read_Recheck (Word.all, Value, Ok);
         Assert (not Ok, "'" & Word.all & "' is refused");
         Assert (Value = 1, "and every hit would be run");
      end loop;
   end Test_Recheck;

   procedure Test_Choose_Default (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Value : Choice;
   begin
      Value := Choose ("", "", "", "");
      Assert (Value.Ok, "read");
      Assert (Value.Expires = Default, "midnight");
      Assert (Value.Recheck = 20, "one in twenty");
   end Test_Choose_Default;

   procedure Test_Choose_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Value : Choice;
   begin
      Value := Choose ("7d", "", "", "50");
      Assert (Value.Ok, "read");
      Assert (Value.Expires = (False, 7 * 24 * Hour), "the option's");
      Assert (Value.Recheck = 50, "the variable's");
   end Test_Choose_One;

   procedure Test_Choose_Both (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Value : Choice;
   begin
      Value := Choose ("7d", "8h", "50", "5");
      Assert (Value.Expires = (False, 8 * Hour), "the shorter");
      Assert (Value.Recheck = 5, "the more often");
      Value := Choose ("midnight", "7d", "5", "50");
      Assert (Value.Expires = (True, 7 * 24 * Hour), "both");
      Assert (Value.Recheck = 5, "in either order");
   end Test_Choose_Both;

   procedure Test_Choose_Bad (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (not Choose ("never", "", "", "").Ok, "the expiry option");
      Assert (not Choose ("", "never", "", "").Ok, "the expiry variable");
      Assert (not Choose ("", "", "0", "").Ok, "the recheck option");
      Assert (not Choose ("", "", "", "0").Ok, "the recheck variable");
   end Test_Choose_Bad;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Mode'Access, "the mode is off, watch or on; unset is watch");
      Register_Routine
        (T, Test_Expiry'Access, "an expiry is midnight or an age");
      Register_Routine
        (T, Test_Bad_Expiry'Access, "any other expiry is refused");
      Register_Routine
        (T, Test_Recheck'Access, "a recheck is a whole number from one");
      Register_Routine
        (T, Test_Choose_Default'Access, "neither given is the default");
      Register_Routine
        (T,
         Test_Choose_One'Access,
         "the one given replaces the default, looser or not");
      Register_Routine
        (T,
         Test_Choose_Both'Access,
         "of the option and the variable the stricter holds");
      Register_Routine
        (T, Test_Choose_Bad'Access, "one that cannot be read spoils them all");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Settings");
   end Name;

end Adacache_Settings_Tests;
