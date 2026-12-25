--  The settings, read from their text.  What cannot be read is refused, and
--  its value is then the strictest there is.

with Adacache.Ages;

package Adacache.Settings
  with Pure, SPARK_Mode
is

   use type Ages.Expiry;

   type Run_Mode is (Off, Watch, On);

   --  Unset ("") is Watch.  A refused mode is Off.
   procedure Read_Mode (Text : String; Mode : out Run_Mode; Ok : out Boolean)
   with Post => (if not Ok then Mode = Off);

   Strictest : constant Ages.Expiry := (At_Midnight => True, Age => 1);

   --  "midnight", or a whole number from 1 and one of s, m, h, d.
   procedure Read_Expiry
     (Text : String; Value : out Ages.Expiry; Ok : out Boolean)
   with Post => (if not Ok then Value = Strictest);

   --  One hit in this many is run anyway.
   subtype Recheck_Rate is Positive range 1 .. 1_000_000;

   Default_Recheck : constant Recheck_Rate := 20;

   --  For a compile, whose result is compared to the byte.
   Compile_Recheck : constant Recheck_Rate := 100;

   procedure Read_Recheck
     (Text : String; Value : out Recheck_Rate; Ok : out Boolean)
   with Post => (if not Ok then Value = 1);

   type Choice is record
      Ok      : Boolean;
      Expires : Ages.Expiry;
      Recheck : Recheck_Rate;
   end record;

   --  What the options and the variables ask for together.  "" is one not
   --  given.  Neither given: the default.  One: that one.  Both: the
   --  stricter.  One that cannot be read: not Ok, and the strictest.
   function Choose
     (Expire_Option, Expire_Variable, Recheck_Option, Recheck_Variable :
        String) return Choice
   with
     Post =>
       (if not Choose'Result.Ok
        then
          Choose'Result.Expires = Strictest
          and then Choose'Result.Recheck = 1);

end Adacache.Settings;
