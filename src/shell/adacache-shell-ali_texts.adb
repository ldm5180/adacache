with Ada.Strings.Unbounded;

with Adacache.Ali_Lines;
with Adacache.Shell.Clocks;
with Adacache.Shell.Roots;

package body Adacache.Shell.Ali_Texts is

   use type Ali_Lines.Line_Kind;

   package Unbounded renames Ada.Strings.Unbounded;

   LF : constant Character := ASCII.LF;

   Blank_Time : constant String (1 .. Ali_Lines.Stamp_Length) :=
     [others => '1'];

   --  Calls Take with each line, its end left off.
   procedure For_Each_Line
     (Whole : String; Take : not null access procedure (Line : String))
   is
      First : Positive := Whole'First;
   begin
      for I in Whole'Range loop
         if Whole (I) = LF then
            declare
               Line : constant String (1 .. I - First) :=
                 Whole (First .. I - 1);
            begin
               Take (Line);
            end;
            First := I + 1;
         end if;
      end loop;
   end For_Each_Line;

   ----------
   -- Read --
   ----------

   function Read (Text_Read, Root : String) return Ali is
      A : Ali;

      procedure Take (Line : String) is
         Found : constant Ali_Lines.Line_Found := Ali_Lines.Read (Line);
         After : Positive;
      begin
         case Found.Kind is
            when Ali_Lines.Dependency   =>
               After := Found.Stamp + Ali_Lines.Stamp_Length;
               A.Sources.Append
                 (Roots.Rooted (Line (Found.First .. Found.Last), Root));
               A.Times.Append (Line (Found.Stamp .. After - 1));
               Unbounded.Append
                 (A.Blank,
                  Line (Line'First .. Found.First - 1)
                  & A.Sources.Last_Element
                  & Line (Found.Last + 1 .. Found.Stamp - 1)
                  & Blank_Time
                  & Line (After .. Line'Last)
                  & LF);

            when Ali_Lines.Added_Switch =>
               null;

            when Ali_Lines.Other        =>
               Unbounded.Append (A.Blank, Line & LF);

            when Ali_Lines.Strange      =>
               A.Ok := False;
         end case;
      end Take;

   begin
      A.Ok := Text_Read /= "" and then Text_Read (Text_Read'Last) = LF;
      if A.Ok then
         For_Each_Line (Text_Read, Take'Access);
         A.Ok := A.Ok and then not A.Sources.Is_Empty;
      end if;
      return A;
   end Read;

   ------------
   -- Filled --
   ------------

   function Filled (Blank, Root : String; Times : Word_List) return String is
      Result : Text;
      Next   : Positive := 1;

      procedure Take (Line : String) is
         Found : constant Ali_Lines.Line_Found := Ali_Lines.Read (Line);
      begin
         if Found.Kind = Ali_Lines.Dependency and then Next <= Times.Last_Index
         then
            Unbounded.Append
              (Result,
               Line (Line'First .. Found.First - 1)
               & Roots.Unrooted (Line (Found.First .. Found.Last), Root)
               & Line (Found.Last + 1 .. Found.Stamp - 1)
               & Times (Next)
               & Line (Found.Stamp + Ali_Lines.Stamp_Length .. Line'Last)
               & LF);
            Next := Next + 1;
         else
            Unbounded.Append (Result, Line & LF);
         end if;
      end Take;

   begin
      For_Each_Line (Blank, Take'Access);
      return To_String (Result);
   end Filled;

   -------------
   -- Time_Of --
   -------------

   function Time_Of (Seconds : Long_Long_Integer) return String is
      Image : constant String := Clocks.Image (Seconds, Zone => 0);
   begin
      return Result : String (1 .. Ali_Lines.Stamp_Length) := Blank_Time do
         declare
            Next : Positive := 1;
         begin
            for C of Image loop
               if C in '0' .. '9' and then Next <= Result'Last then
                  Result (Next) := C;
                  Next := Next + 1;
               end if;
            end loop;
         end;
      end return;
   end Time_Of;

end Adacache.Shell.Ali_Texts;
