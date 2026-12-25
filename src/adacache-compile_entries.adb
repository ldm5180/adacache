package body Adacache.Compile_Entries
  with SPARK_Mode
is

   use type Records.Kind;

   ----------
   -- Head --
   ----------

   function Head (Key, Ali, Object : String) return String
   is (Records.Image (Records.Format, Current)
       & Records.Image (Records.Entry_Key, Key)
       & Records.Image (Records.Output_Text, Ali)
       & Records.Image (Records.Content, Object));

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

   -----------
   -- Parse --
   -----------

   function Parse (Text : String) return Layout is
      E       : Layout;
      Version : Span;
      From    : Positive := 1;
      Ok      : Boolean := True;

      function Says (S : Span) return String
      is (Text (S.First .. S.Last))
      with Pre => Within (S, Text);
   begin
      Take (Text, Records.Format, From, Version, Ok);
      Take (Text, Records.Entry_Key, From, E.Key, Ok);
      Take (Text, Records.Output_Text, From, E.Ali, Ok);
      Take (Text, Records.Content, From, E.Object, Ok);
      E.Covered := From - 1;
      Take (Text, Records.Checksum, From, E.Check, Ok);
      E.Ok :=
        Ok
        and then From = Text'Last + 1
        and then Says (Version) = Current
        and then Names.Is_Digest (Says (E.Key))
        and then Names.Is_Digest (Says (E.Check));
      return E;
   end Parse;

end Adacache.Compile_Entries;
