--  A stored pass as text: a fixed run of records, a checksum last.  The
--  parser takes that and nothing else.

with Adacache.Ages;
with Adacache.Names;
with Adacache.Numbers;

package Adacache.Entries
  with Pure, SPARK_Mode
is

   --  This format.  An entry of any other is refused.
   Current : constant String := "1";

   --  The most output, of each stream, an entry keeps.
   Max_Output : constant := 2**20;

   Max_Text : constant := 3 * Max_Output;

   --  Text (First .. Last) of the text that was parsed.
   type Span is record
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   type Layout is record
      Ok                               : Boolean := False;
      Name, Key, Output, Errors, Check : Span;
      Started                          : Ages.Moment := 0;
      Took                             : Numbers.Count := 0;
      Covered                          : Natural := 0;
   end record;

   function Within (S : Span; Text : String) return Boolean
   is (S.First >= Text'First
       and then S.Last <= Text'Last
       and then S.First - 1 <= S.Last);

   --  Everything but the checksum, which is the digest of this.
   function Head
     (Name, Key      : String;
      Started        : Ages.Moment;
      Took           : Numbers.Count;
      Output, Errors : String) return String
   with
     Pre =>
       Names.Is_Name (Name)
       and then Names.Is_Digest (Key)
       and then Output'Length <= Max_Output
       and then Errors'Length <= Max_Output;

   --  Whoever parses still has to compare the digest of Text (1 .. Covered)
   --  with the checksum, and the key with the one asked for.
   function Parse (Text : String) return Layout
   with
     Pre  => Text'First = 1 and then Text'Last in 0 .. Max_Text,
     Post =>
       (if Parse'Result.Ok
        then
          Within (Parse'Result.Name, Text)
          and then Within (Parse'Result.Key, Text)
          and then Within (Parse'Result.Output, Text)
          and then Within (Parse'Result.Errors, Text)
          and then Within (Parse'Result.Check, Text)
          and then Parse'Result.Covered <= Text'Last
          and then Names.Is_Name
                     (Text (Parse'Result.Name.First .. Parse'Result.Name.Last))
          and then Names.Is_Digest
                     (Text (Parse'Result.Key.First .. Parse'Result.Key.Last))
          and then Names.Is_Digest
                     (Text
                        (Parse'Result.Check.First
                         .. Parse'Result.Check.Last)));

end Adacache.Entries;
