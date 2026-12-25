--  A stored compile as text: a fixed run of records, a checksum last.  The
--  parser takes that and nothing else.

with Adacache.Names;
with Adacache.Records;

package Adacache.Compile_Entries
  with Pure, SPARK_Mode
is

   --  This format.  An entry of any other is refused.
   Current : constant String := "compile 1";

   --  The longest .ali and the largest object an entry keeps.
   Max_Part : constant := Records.Max_Content;

   Max_Text : constant := 2 * Max_Part + 2**10;

   --  Text (First .. Last) of the text that was parsed.
   type Span is record
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   type Layout is record
      Ok                      : Boolean := False;
      Key, Ali, Object, Check : Span;
      Covered                 : Natural := 0;
   end record;

   function Within (S : Span; Text : String) return Boolean
   is (S.First >= Text'First
       and then S.Last <= Text'Last
       and then S.First - 1 <= S.Last);

   --  Everything but the checksum, which is the digest of this.
   function Head (Key, Ali, Object : String) return String
   with
     Pre =>
       Key'Length = Names.Digest_Length
       and then Ali'Length <= Max_Part
       and then Object'Length <= Max_Part;

   --  Whoever parses still has to compare the digest of Text (1 .. Covered)
   --  with the checksum, and the key with the one asked for.
   function Parse (Text : String) return Layout
   with
     Pre  => Text'First = 1 and then Text'Last in 0 .. Max_Text,
     Post =>
       (if Parse'Result.Ok
        then
          Within (Parse'Result.Key, Text)
          and then Within (Parse'Result.Ali, Text)
          and then Within (Parse'Result.Object, Text)
          and then Within (Parse'Result.Check, Text)
          and then Parse'Result.Covered <= Text'Last
          and then Names.Is_Digest
                     (Text (Parse'Result.Key.First .. Parse'Result.Key.Last))
          and then Names.Is_Digest
                     (Text
                        (Parse'Result.Check.First
                         .. Parse'Result.Check.Last)));

end Adacache.Compile_Entries;
