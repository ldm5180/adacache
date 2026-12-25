with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Adacache.Ages;
with Adacache.Journal;
with Adacache.Numbers;
with Adacache.Shell.Files;
with Adacache.Shell.Inputs;
with Adacache.Verdicts;

package body Adacache.Shell.Reports is

   use type Files.File_Kind;
   use type Verdicts.Verdict;

   New_Line : constant Character := ASCII.LF;

   --  What the plan's stage 3 asks for before a hit is served.
   Hits_Wanted : constant := 300;
   Days_Wanted : constant := 14;

   ------------
   -- Tallied --
   ------------

   type Tally is record
      Sum     : Journal.Totals;
      Strange : Numbers.Count := 0;  --  lines that do not read
      Alone   : Numbers.Count := 0;  --  runs it left alone
      Served  : Numbers.Count := 0;
   end record;

   procedure Take_Line (T : in out Tally; Line, Name : String) is
      P : constant Journal.Parsed :=
        (if Line'Length <= Journal.Max_Line
         then Journal.Parse (Line)
         else (others => <>));
   begin
      if not P.Ok then
         T.Strange := T.Strange + 1;
      elsif Name = "" or else Line (P.First .. P.Last) = Name then
         Journal.Add (T.Sum, P.What);
         if P.What.Judged in Verdicts.Run_Off .. Verdicts.Run_Stopped then
            T.Alone := T.Alone + 1;
         elsif P.What.Judged = Verdicts.Serve then
            T.Served := T.Served + 1;
         end if;
      end if;
   end Take_Line;

   --  The journal at Path, all of it or the lines of that name.
   function Tallied (Path, Name : String) return Tally is
      File : Ada.Text_IO.File_Type;
      T    : Tally;
   begin
      if Files.Look (Path).Kind = Files.Ordinary then
         Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
         while not Ada.Text_IO.End_Of_File (File) loop
            Take_Line (T, Ada.Text_IO.Get_Line (File), Name);
         end loop;
         Ada.Text_IO.Close (File);
      end if;
      return T;
   end Tallied;

   ----------
   -- Line --
   ----------

   function Line (Label, Value : String) return String
   is (Ada.Strings.Fixed.Head (Label, 34) & Value & New_Line);

   function Number (Value : Numbers.Count) return String renames Numbers.Image;

   function Seconds (Milliseconds : Numbers.Count) return String
   is (Number (Milliseconds / 1_000)
       & "."
       & Number (Milliseconds / 100 mod 10)
       & " s");

   function Percent (Part, Whole : Numbers.Count) return String
   is (if Whole = 0 then "" else ", " & Number (Part * 100 / Whole) & "%");

   ----------------
   -- Of_Compiles --
   ----------------

   function Of_Compiles (S : Stores.Store; Name : String) return String is
      T : constant Tally :=
        Tallied (Stores.Journal_Path (S, Compiled => True), Name);
   begin
      return
        (if T.Sum.Runs = 0
         then ""
         else
           Line ("compiles", Number (T.Sum.Runs))
           & Line ("compiles that were hits", Number (T.Sum.Hits))
           & Line ("compiles served", Number (T.Served))
           & Line ("compiles left alone", Number (T.Alone))
           & Line ("false hits of compiles", Number (T.Sum.False_Hits))
           & Line ("the compiler took", Seconds (T.Sum.Took))
           & Line ("looking compiles up took", Seconds (T.Sum.Looked)));
   end Of_Compiles;

   -----------
   -- Stats --
   -----------

   function Stats (S : Stores.Store; Name : String) return String is
      T      : constant Tally := Tallied (Stores.Journal_Path (S), Name);
      Sum    : Journal.Totals renames T.Sum;
      Days   : constant Numbers.Count :=
        Numbers.Count'Max (0, Sum.Last_Hit - Sum.First_Hit) / Ages.Day;
      Result : Text :=
        +(Line ("runs", Number (Sum.Runs))
          & Line ("would-be hits", Number (Sum.Hits))
          & Line ("false hits", Number (Sum.False_Hits))
          & Line
              ("hits with none false since",
               Number (Sum.Hits_Since) & " of" & Integer'Image (Hits_Wanted))
          & Line
              ("days those span",
               Number (Days) & " of" & Integer'Image (Days_Wanted))
          & Line ("the commands took", Seconds (Sum.Took))
          & Line
              ("hits would have saved",
               Seconds (Sum.Saved) & Percent (Sum.Saved, Sum.Took))
          & Line ("looking up took", Seconds (Sum.Looked)));

      use Ada.Strings.Unbounded;
   begin
      if T.Strange > 0 then
         Append (Result, Line ("lines that do not read", Number (T.Strange)));
      end if;
      for Stopped of Stores.Stopped_Names (S) loop
         Append (Result, Line ("stopped", Stopped));
      end loop;
      return To_String (Result) & Of_Compiles (S, Name);
   end Stats;

   package Value_Maps is new
     Ada.Containers.Indefinite_Ordered_Maps (String, String);

   ----------
   -- Mapped --
   ----------

   --  Each input by what it is and its name.
   function Mapped (Items : Inputs.Item_Lists.Vector) return Value_Maps.Map is
      Result : Value_Maps.Map;
   begin
      for I of Items loop
         declare
            Kind : constant String :=
              Ada.Characters.Handling.To_Lower (I.Kind'Image);
         begin
            Result.Include
              (Kind & " " & To_String (I.Name), To_String (I.Value));
         end;
      end loop;
      return Result;
   end Mapped;

   ---------
   -- Why --
   ---------

   function Why (S : Stores.Store; Name : String) return String is
      use Ada.Strings.Unbounded;
      Last, Previous : Inputs.Item_Lists.Vector;
      Ok             : Boolean;
      Result         : Text;
      Reason         : constant String := Stores.Place (S, "reasons", Name);
      Whole          : Files.Text_Access;
   begin
      Files.Read_Whole (Reason, 2**16, Whole, Ok);
      if Ok then
         Result := +(Name & ": " & Whole.all & New_Line);
         Files.Free (Whole);
         return To_String (Result);
      end if;
      Stores.Last_Inputs (S, Name, Last, Previous, Ok);
      if not Ok then
         return Name & " has not run twice" & New_Line;
      end if;
      declare
         Now    : constant Value_Maps.Map := Mapped (Last);
         Before : constant Value_Maps.Map := Mapped (Previous);
      begin
         for C in Now.Iterate loop
            if not Before.Contains (Value_Maps.Key (C)) then
               Append (Result, "new      " & Value_Maps.Key (C) & New_Line);
            elsif Before (Value_Maps.Key (C)) /= Value_Maps.Element (C) then
               Append (Result, "changed  " & Value_Maps.Key (C) & New_Line);
            end if;
         end loop;
         for C in Before.Iterate loop
            if not Now.Contains (Value_Maps.Key (C)) then
               Append (Result, "gone     " & Value_Maps.Key (C) & New_Line);
            end if;
         end loop;
      end;
      return
        (if Result = ""
         then
           "the last two runs of " & Name & " had the same inputs" & New_Line
         else To_String (Result));
   end Why;

end Adacache.Shell.Reports;
