with Ada.Calendar.Conversions;
with Ada.Calendar.Formatting;
with Ada.Calendar.Time_Zones;
with Ada.Real_Time;
with Interfaces.C;

package body Adacache.Shell.Clocks is

   package Conversions renames Ada.Calendar.Conversions;
   package Zones renames Ada.Calendar.Time_Zones;

   function Now return Ages.Moment
   is (Ages.Moment (Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

   function To_Time (At_Moment : Ages.Moment) return Ada.Calendar.Time
   is (Conversions.To_Ada_Time_64 (Interfaces.C.long_long (At_Moment)));

   function Zone (At_Moment : Ages.Moment) return Ages.Offset
   is (Ages.Offset (Zones.Local_Time_Offset (To_Time (At_Moment))) * 60);

   function Milliseconds return Numbers.Count is
      use Ada.Real_Time;
      Whole : Seconds_Count;
      Part  : Time_Span;
   begin
      Split (Clock, Whole, Part);
      return
        Numbers.Count (Whole)
        * 1_000
        + Numbers.Count (Part / Ada.Real_Time.Milliseconds (1));
   end Milliseconds;

   function Image (At_Moment : Ages.Moment; Zone : Ages.Offset) return String
   is (Ada.Calendar.Formatting.Image
         (To_Time (At_Moment), Time_Zone => Zones.Time_Offset (Zone / 60)));

end Adacache.Shell.Clocks;
