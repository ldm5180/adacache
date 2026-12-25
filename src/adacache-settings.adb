with Adacache.Numbers;

package body Adacache.Settings
  with SPARK_Mode
is

   ---------------
   -- Read_Mode --
   ---------------

   procedure Read_Mode (Text : String; Mode : out Run_Mode; Ok : out Boolean)
   is
   begin
      Ok := True;
      if Text = "" or else Text = "watch" then
         Mode := Watch;
      elsif Text = "on" then
         Mode := On;
      else
         Mode := Off;
         Ok := Text = "off";
      end if;
   end Read_Mode;

   -------------
   -- Unit_Of --
   -------------

   --  The seconds in the unit Letter names, zero when it names none.
   function Unit_Of (Letter : Character) return Numbers.Count
   is (case Letter is
         when 's'    => 1,
         when 'm'    => 60,
         when 'h'    => Ages.Hour,
         when 'd'    => Ages.Day,
         when others => 0);

   -----------------
   -- Read_Expiry --
   -----------------

   procedure Read_Expiry
     (Text : String; Value : out Ages.Expiry; Ok : out Boolean)
   is
      Number, Unit : Numbers.Count;
   begin
      Value := Strictest;
      Ok := Text = "midnight";
      if Ok then
         Value := Ages.Default;
         return;
      elsif Text'Length < 2 then
         return;
      end if;
      Numbers.Read (Text (Text'First .. Text'Last - 1), Number, Ok);
      Unit := Unit_Of (Text (Text'Last));
      Ok := Ok and then Unit > 0 and then Number in 1 .. Ages.Longest / Unit;
      if Ok then
         Value := (At_Midnight => False, Age => Number * Unit);
      end if;
   end Read_Expiry;

   ------------------
   -- Read_Recheck --
   ------------------

   procedure Read_Recheck
     (Text : String; Value : out Recheck_Rate; Ok : out Boolean)
   is
      Number : Numbers.Count;
   begin
      Numbers.Read (Text, Number, Ok);
      Ok := Ok and then Number in 1 .. Numbers.Count (Recheck_Rate'Last);
      Value := (if Ok then Recheck_Rate (Number) else 1);
   end Read_Recheck;

   -------------------
   -- Choose_Expiry --
   -------------------

   procedure Choose_Expiry
     (Option, Variable : String; Value : out Ages.Expiry; Ok : out Boolean)
   is
      Other    : Ages.Expiry;
      Other_Ok : Boolean;
   begin
      if Option = "" and then Variable = "" then
         Value := Ages.Default;
         Ok := True;
      elsif Option = "" then
         Read_Expiry (Variable, Value, Ok);
      elsif Variable = "" then
         Read_Expiry (Option, Value, Ok);
      else
         Read_Expiry (Option, Value, Ok);
         Read_Expiry (Variable, Other, Other_Ok);
         Value := Ages.Stricter (Value, Other);
         Ok := Ok and then Other_Ok;
      end if;
   end Choose_Expiry;

   --------------------
   -- Choose_Recheck --
   --------------------

   procedure Choose_Recheck
     (Option, Variable : String; Value : out Recheck_Rate; Ok : out Boolean)
   is
      Other    : Recheck_Rate;
      Other_Ok : Boolean;
   begin
      if Option = "" and then Variable = "" then
         Value := Default_Recheck;
         Ok := True;
      elsif Option = "" then
         Read_Recheck (Variable, Value, Ok);
      elsif Variable = "" then
         Read_Recheck (Option, Value, Ok);
      else
         Read_Recheck (Option, Value, Ok);
         Read_Recheck (Variable, Other, Other_Ok);
         Value := Recheck_Rate'Min (Value, Other);
         Ok := Ok and then Other_Ok;
      end if;
   end Choose_Recheck;

   ------------
   -- Choose --
   ------------

   function Choose
     (Expire_Option, Expire_Variable, Recheck_Option, Recheck_Variable :
        String) return Choice
   is
      Expires                : Ages.Expiry;
      Recheck                : Recheck_Rate;
      Expires_Ok, Recheck_Ok : Boolean;
   begin
      Choose_Expiry (Expire_Option, Expire_Variable, Expires, Expires_Ok);
      Choose_Recheck (Recheck_Option, Recheck_Variable, Recheck, Recheck_Ok);
      return
        (if Expires_Ok and then Recheck_Ok
         then (True, Expires, Recheck)
         else (False, Strictest, 1));
   end Choose;

end Adacache.Settings;
