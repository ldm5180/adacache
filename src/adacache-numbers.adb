package body Adacache.Numbers
  with SPARK_Mode
is

   procedure Read (Text : String; Value : out Count; Ok : out Boolean) is
   begin
      Value := 0;
      Ok :=
        Text'Length in 1 .. Max_Digits
        and then All_Digits (Text)
        and then (Text'Length = 1 or else Text (Text'First) /= '0');
      if not Ok then
         return;
      end if;
      for I in Text'Range loop
         pragma Loop_Invariant (Value < 10**(I - Text'First));
         Value :=
           Value * 10 + (Character'Pos (Text (I)) - Character'Pos ('0'));
      end loop;
   end Read;

   function Image (Value : Count) return String is
      Signed : constant String := Value'Image;
      Result : constant String (1 .. Signed'Length - 1) :=
        Signed (Signed'First + 1 .. Signed'Last);
   begin
      return Result;
   end Image;

end Adacache.Numbers;
