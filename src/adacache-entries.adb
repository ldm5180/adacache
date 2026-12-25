with Adacache.Records;

package body Adacache.Entries
  with SPARK_Mode
is

   use type Records.Kind;

   ----------
   -- Head --
   ----------

   function Head
     (Name, Key      : String;
      Started        : Ages.Moment;
      Took           : Numbers.Count;
      Output, Errors : String) return String
   is (Records.Image (Records.Format, Current)
       & Records.Image (Records.Command_Name, Name)
       & Records.Image (Records.Entry_Key, Key)
       & Records.Image (Records.Start_Time, Numbers.Image (Started))
       & Records.Image (Records.Duration_Ms, Numbers.Image (Took))
       & Records.Image (Records.Output_Text, Output)
       & Records.Image (Records.Error_Text, Errors));

   ----------
   -- Take --
   ----------

   --  The record at From, when it is one of kind Wanted: its content, and
   --  From past it.  Ok stays False once it is.
   procedure Take
     (Text   : String;
      Wanted : Records.Kind;
      From   : in out Positive;
      Where  : out Span;
      Ok     : in out Boolean)
   with
     Pre  =>
       Text'First = 1
       and then Text'Last in 0 .. Max_Text
       and then From <= Text'Last + 1,
     Post =>
       From <= Text'Last + 1
       and then (if Ok
                 then
                   Ok'Old
                   and then Within (Where, Text)
                   and then From = Where.Last + 1)
   is
      Found : Records.Kind;
      Whole : Boolean;
   begin
      Records.Next (Text, From, Found, Where.First, Where.Last, Whole);
      Ok := Ok and then Whole and then Found = Wanted;
      if Ok then
         From := Where.Last + 1;
      else
         Where := (1, 0);
      end if;
   end Take;

   -----------------
   -- Take_Number --
   -----------------

   procedure Take_Number
     (Text   : String;
      Wanted : Records.Kind;
      From   : in out Positive;
      Value  : out Numbers.Count;
      Ok     : in out Boolean)
   with
     Pre  =>
       Text'First = 1
       and then Text'Last in 0 .. Max_Text
       and then From <= Text'Last + 1,
     Post => From <= Text'Last + 1 and then (if Ok then Ok'Old)
   is
      Where : Span;
      Read  : Boolean;
   begin
      Value := 0;
      Take (Text, Wanted, From, Where, Ok);
      if Ok then
         Numbers.Read (Text (Where.First .. Where.Last), Value, Read);
         Ok := Read;
      end if;
   end Take_Number;

   -----------
   -- Parse --
   -----------

   function Parse (Text : String) return Layout is
      E       : Layout;
      Version : Span;
      From    : Positive := 1;
      Started : Numbers.Count;
      Ok      : Boolean := True;

      function Says (S : Span) return String
      is (Text (S.First .. S.Last))
      with Pre => Within (S, Text);
   begin
      Take (Text, Records.Format, From, Version, Ok);
      Take (Text, Records.Command_Name, From, E.Name, Ok);
      Take (Text, Records.Entry_Key, From, E.Key, Ok);
      Take_Number (Text, Records.Start_Time, From, Started, Ok);
      Take_Number (Text, Records.Duration_Ms, From, E.Took, Ok);
      Take (Text, Records.Output_Text, From, E.Output, Ok);
      Take (Text, Records.Error_Text, From, E.Errors, Ok);
      E.Covered := From - 1;
      Take (Text, Records.Checksum, From, E.Check, Ok);
      E.Ok :=
        Ok
        and then From = Text'Last + 1
        and then Says (Version) = Current
        and then Names.Is_Name (Says (E.Name))
        and then Names.Is_Digest (Says (E.Key))
        and then Names.Is_Digest (Says (E.Check))
        and then Started <= Ages.Moment'Last;
      if E.Ok then
         E.Started := Started;
      end if;
      return E;
   end Parse;

end Adacache.Entries;
