--  When a pass is too old to stand for a run.  Age counts from the start of
--  the real run.

package Adacache.Ages
  with Pure, SPARK_Mode
is

   --  Seconds since 1970, UTC.
   subtype Moment is Long_Long_Integer range 0 .. 10**12;

   Hour : constant := 3_600;
   Day  : constant := 24 * Hour;

   --  Local time less UTC, in seconds.
   subtype Offset is Long_Long_Integer range -Day .. Day;

   subtype Age_Limit is Long_Long_Integer range 1 .. 3_650 * Day;

   Longest : constant Age_Limit := Age_Limit'Last;

   --  A pass dies at Age, and at midnight too when At_Midnight.
   type Expiry is record
      At_Midnight : Boolean;
      Age         : Age_Limit;
   end record;

   Default : constant Expiry := (At_Midnight => True, Age => Longest);

   function Date (At_Moment : Moment; Zone : Offset) return Long_Long_Integer
   is ((At_Moment + Zone + Day) / Day);

   --  Whether Now is another date than Start: UTC's, or the local one.
   function Date_Changed
     (Start, Now : Moment; Start_Zone, Now_Zone : Offset) return Boolean
   is (Date (Start, 0) /= Date (Now, 0)
       or else Date (Start, Start_Zone) /= Date (Now, Now_Zone));

   --  Whether a pass whose run began at Start has expired by Now.  One from
   --  the future has: the clock was set back, and no age can be told.
   function Expired
     (Rule : Expiry; Start, Now : Moment; Start_Zone, Now_Zone : Offset)
      return Boolean
   is (Now < Start
       or else Now - Start >= Rule.Age
       or else (Rule.At_Midnight
                and then Date_Changed (Start, Now, Start_Zone, Now_Zone)));

   --  The expiry under which a pass must satisfy both.
   function Stricter (A, B : Expiry) return Expiry
   is ((At_Midnight => A.At_Midnight or else B.At_Midnight,
        Age         => Age_Limit'Min (A.Age, B.Age)));

   --  Stricter means just that: dead under either is dead under both.
   procedure Lemma_Stricter
     (A, B : Expiry; Start, Now : Moment; Start_Zone, Now_Zone : Offset)
   with
     Ghost,
     Global => null,
     Post   =>
       Expired (Stricter (A, B), Start, Now, Start_Zone, Now_Zone)
       = (Expired (A, Start, Now, Start_Zone, Now_Zone)
          or else Expired (B, Start, Now, Start_Zone, Now_Zone));

end Adacache.Ages;
