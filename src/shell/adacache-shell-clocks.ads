--  The clock, the one place it is read.

with Adacache.Ages;
with Adacache.Numbers;

package Adacache.Shell.Clocks is

   function Now return Ages.Moment;

   --  Local time less UTC at that moment.
   function Zone (At_Moment : Ages.Moment) return Ages.Offset;

   --  A clock that is never set, for how long a thing took.
   function Milliseconds return Numbers.Count;

   --  YYYY-MM-DD HH:MM:SS, local.
   function Image (At_Moment : Ages.Moment; Zone : Ages.Offset) return String;

end Adacache.Shell.Clocks;
