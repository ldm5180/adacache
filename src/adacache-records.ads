--  The one encoding: a record is its kind, its content's length and its
--  content.  What is hashed into a key and what an entry's file holds are
--  both a run of records, so no two different runs are one text
--  (Lemma_Injective).

package Adacache.Records
  with Pure, SPARK_Mode
is

   --  A new kind goes last, and any other change is a new Entries.Current.
   type Kind is
     (Format,
      Command_Name,
      Entry_Key,
      Start_Time,
      Duration_Ms,
      Output_Text,
      Error_Text,
      Checksum,
      Tool,
      Program,
      Argument,
      Working_Dir,
      Library,
      File,
      Link,
      Folder,
      Variable,
      Unset_Variable,
      Zone,
      Machine,
      Box,
      Content,
      Permissions,
      Writable);

   Head_Length : constant := 5;
   Max_Content : constant := 2**24;

   subtype Content_Length is Natural range 0 .. Max_Content;
   subtype Head_Text is String (1 .. Head_Length);

   function Code (K : Kind) return Character
   is (Character'Val (Kind'Pos (K) + 1));

   --  The length written in a head: four digits to the base 256.
   function Length_In (Head : Head_Text) return Long_Long_Integer
   is (Character'Pos (Head (2))
       * 2**24
       + Character'Pos (Head (3)) * 2**16
       + Character'Pos (Head (4)) * 2**8
       + Character'Pos (Head (5)));

   function Head (K : Kind; Length : Content_Length) return Head_Text
   with
     Post =>
       Head'Result (1) = Code (K)
       and then Length_In (Head'Result) = Long_Long_Integer (Length);

   function Image (K : Kind; Content : String) return String
   is (Head (K, Content'Length) & Content)
   with Pre => Content'Length <= Max_Content;

   --  Two texts that begin with a record and are equal begin with the same
   --  record, and what follows it is equal.
   procedure Lemma_Injective (K1, K2 : Kind; C1, C2, R1, R2 : String)
   with
     Ghost,
     Global => null,
     Pre    =>
       C1'Length <= Max_Content
       and then C2'Length <= Max_Content
       and then R1'Length <= Max_Content
       and then R2'Length <= Max_Content
       and then Image (K1, C1) & R1 = Image (K2, C2) & R2,
     Post   => K1 = K2 and then C1 = C2 and then R1 = R2;

   --  The record that starts at Text (From): its kind, and its content,
   --  Text (First .. Last).  Not Ok when no whole record starts there.
   procedure Next
     (Text  : String;
      From  : Positive;
      K     : out Kind;
      First : out Positive;
      Last  : out Natural;
      Ok    : out Boolean)
   with
     Pre  =>
       Text'First = 1
       and then Text'Last < Positive'Last - Head_Length
       and then From <= Text'Last + 1,
     Post =>
       (if Ok
        then
          From <= Text'Last - Head_Length + 1
          and then First = From + Head_Length
          and then Last in First - 1 .. Text'Last
          and then Last - First + 1 <= Max_Content
          and then Text (From .. First - 1) = Head (K, Last - First + 1));

end Adacache.Records;
