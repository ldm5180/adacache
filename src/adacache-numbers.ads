--  Whole numbers as text: digits alone, one spelling each.

package Adacache.Numbers
  with Pure, SPARK_Mode
is

   Max_Digits : constant := 15;

   subtype Count is Long_Long_Integer range 0 .. 10**Max_Digits - 1;

   function All_Digits (Text : String) return Boolean
   is (for all C of Text => C in '0' .. '9');

   --  The number Text spells.  Refused, with a zero Value: anything but
   --  digits, a leading zero, no digits, more than Max_Digits of them.
   procedure Read (Text : String; Value : out Count; Ok : out Boolean)
   with
     Post =>
       (if Ok
        then
          Text'Length in 1 .. Max_Digits
          and then All_Digits (Text)
          and then (Text'Length = 1 or else Text (Text'First) /= '0')
        else Value = 0);

   function Image (Value : Count) return String
   with Post => Image'Result'First = 1 and then Image'Result'Length <= 20;

end Adacache.Numbers;
