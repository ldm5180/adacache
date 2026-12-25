package body Adacache.Journal
  with SPARK_Mode
is

   Tab : constant Character := ASCII.HT;

   --  This format, first in a line, and what ends one: a line cut short is
   --  not taken for a shorter name's.
   Version : constant String := "1";
   Closing : constant String := ".";

   function Flag (Value : Boolean) return String
   is (if Value then "1" else "0");

   function Number (Value : Numbers.Count) return String renames Numbers.Image;

   -----------
   -- Image --
   -----------

   function Image (What : Event; Name : String) return String
   is (Version
       & Tab
       & Number (What.At_Moment)
       & Tab
       & Number (Verdicts.Verdict'Pos (What.Judged))
       & Tab
       & Number (Numbers.Count (What.Code))
       & Tab
       & Flag (What.False_Hit)
       & Tab
       & Flag (What.Stored)
       & Tab
       & Number (What.Took)
       & Tab
       & Number (What.Looked)
       & Tab
       & Name
       & Tab
       & Closing);

   ----------
   -- Take --
   ----------

   --  The field at From, up to a tab, Line (First .. Last), and From past the
   --  tab.  Not Ok when there is no tab.
   procedure Take
     (Line  : String;
      From  : in out Positive;
      First : out Positive;
      Last  : out Natural;
      Ok    : in out Boolean)
   with
     Pre  =>
       Line'First = 1
       and then Line'Last in 0 .. 2**16
       and then From <= Line'Last + 1,
     Post =>
       From <= Line'Last + 1
       and then First <= Line'Last + 1
       and then Last in First - 1 .. Line'Last
   is
   begin
      First := From;
      Last := From - 1;
      for I in From .. Line'Last loop
         if Line (I) = Tab then
            Last := I - 1;
            From := I + 1;
            return;
         end if;
      end loop;
      Ok := False;
   end Take;

   -----------------
   -- Take_Number --
   -----------------

   --  The field at From as a number of Limit or less.
   procedure Take_Number
     (Line  : String;
      Limit : Numbers.Count;
      From  : in out Positive;
      Value : out Numbers.Count;
      Ok    : in out Boolean)
   with
     Pre  =>
       Line'First = 1
       and then Line'Last in 0 .. 2**16
       and then From <= Line'Last + 1,
     Post => From <= Line'Last + 1 and then Value <= Limit
   is
      First : Positive;
      Last  : Natural;
      Read  : Boolean;
   begin
      Take (Line, From, First, Last, Ok);
      Numbers.Read (Line (First .. Last), Value, Read);
      Ok := Ok and then Read and then Value <= Limit;
      if not Ok then
         Value := 0;
      end if;
   end Take_Number;

   -----------
   -- Parse --
   -----------

   function Parse (Line : String) return Parsed is
      P                                          : Parsed;
      From                                       : Positive := 1;
      Ok                                         : Boolean := True;
      Form, Start, Judged, Code, False_Hit, Kept : Numbers.Count;
   begin
      Take_Number (Line, 1, From, Form, Ok);
      Take_Number (Line, Ages.Moment'Last, From, Start, Ok);
      Take_Number
        (Line, Verdicts.Verdict'Pos (Verdicts.Verdict'Last), From, Judged, Ok);
      Take_Number (Line, Numbers.Count (Exit_Code'Last), From, Code, Ok);
      Take_Number (Line, 1, From, False_Hit, Ok);
      Take_Number (Line, 1, From, Kept, Ok);
      Take_Number (Line, Numbers.Count'Last, From, P.What.Took, Ok);
      Take_Number (Line, Numbers.Count'Last, From, P.What.Looked, Ok);
      Take (Line, From, P.First, P.Last, Ok);
      P.What.At_Moment := Start;
      P.What.Judged := Verdicts.Verdict'Val (Judged);
      P.What.Code := Exit_Code (Code);
      P.What.False_Hit := False_Hit = 1;
      P.What.Stored := Kept = 1;
      P.Ok :=
        Ok
        and then Form = 1
        and then Line (From .. Line'Last) = Closing
        and then Names.Is_Name (Line (P.First .. P.Last));
      return P;
   end Parse;

   ----------
   -- Plus --
   ----------

   --  The sum, or the most a count can be.
   function Plus (A, B : Numbers.Count) return Numbers.Count
   is (if A > Numbers.Count'Last - B then Numbers.Count'Last else A + B);

   ---------
   -- Add --
   ---------

   procedure Add (T : in out Totals; What : Event) is
   begin
      T.Runs := Plus (T.Runs, 1);
      T.Took := Plus (T.Took, What.Took);
      T.Looked := Plus (T.Looked, What.Looked);
      if not Verdicts.Is_Hit (What.Judged) then
         if What.False_Hit then
            T.Hits_Since := 0;
         end if;
         return;
      end if;
      T.Hits := Plus (T.Hits, 1);
      if What.False_Hit then
         T.False_Hits := Plus (T.False_Hits, 1);
         T.Hits_Since := 0;
         return;
      end if;
      if T.Hits_Since = 0 then
         T.First_Hit := What.At_Moment;
      end if;
      T.Hits_Since := Plus (T.Hits_Since, 1);
      T.Last_Hit := What.At_Moment;
      T.Saved :=
        Plus (T.Saved, Numbers.Count'Max (0, What.Took - What.Looked));
   end Add;

end Adacache.Journal;
