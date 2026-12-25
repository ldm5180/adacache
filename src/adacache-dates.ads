--  Whether a source may have the compiler put the date or the time into the
--  object, which is then another at each compile.

package Adacache.Dates
  with Pure, SPARK_Mode
is

   --  It has the name of one of the three functions that do, in any case of
   --  letters.  GNAT knows them by their names, whoever declares them, so the
   --  name is what counts and not a use of GNAT.Source_Info, whose others
   --  tell of the source alone.
   function May_Tell (Source : String) return Boolean
   with Pre => Source'First = 1 and then Source'Last < Positive'Last;

end Adacache.Dates;
