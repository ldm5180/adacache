package body Adacache.Dates
  with SPARK_Mode
is

   Date     : constant String := "compilation_date";
   Time     : constant String := "compilation_time";
   Iso_Date : constant String := "compilation_iso_date";

   function Small (C : Character) return Character
   is (if C in 'A' .. 'Z' then Character'Val (Character'Pos (C) + 32) else C);

   --  Word, which is in small letters, starts at From.
   function Is_At (Source, Word : String; From : Positive) return Boolean
   is (Word'Length <= Source'Last - From + 1
       and then (for all I in Word'Range =>
                   Small (Source (From + (I - 1))) = Word (I)))
   with
     Pre =>
       Source'First = 1
       and then Source'Last < Positive'Last
       and then Word'First = 1
       and then From in Source'Range;

   function May_Tell (Source : String) return Boolean
   is (for some I in Source'Range =>
         Small (Source (I)) = 'c'
         and then (Is_At (Source, Date, I)
                   or else Is_At (Source, Time, I)
                   or else Is_At (Source, Iso_Date, I)));

end Adacache.Dates;
