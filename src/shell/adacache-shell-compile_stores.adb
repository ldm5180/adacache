with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with GNAT.SHA256;

with Adacache.Compile_Entries;
with Adacache.Records;
with Adacache.Shell.Ali_Texts;
with Adacache.Shell.Posix;
with Adacache.Shell.Roots;

package body Adacache.Shell.Compile_Stores is

   use type Files.File_Kind;

   package Unbounded renames Ada.Strings.Unbounded;

   LF : constant Character := ASCII.LF;

   --  The most lists an ask keeps, and the most text they are.
   Max_Lists : constant := 8;
   Max_Text  : constant := 2**22;

   package List_Lists is new Ada.Containers.Vectors (Positive, Word_List);

   --------------
   -- Lists_Of --
   --------------

   --  A name on each line, and an empty line after each list.
   function Lists_Of
     (S : Stores.Store; Asked : Digest_Text) return List_Lists.Vector
   is
      Whole  : Files.Text_Access;
      Ok     : Boolean;
      First  : Positive := 1;
      Result : List_Lists.Vector;
      List   : Word_List;
   begin
      Files.Read_Whole (Stores.Place (S, "lists", Asked), Max_Text, Whole, Ok);
      if not Ok then
         return Result;
      end if;
      for I in Whole'Range loop
         if Whole (I) = LF then
            if First < I then
               List.Append (Whole (First .. I - 1));
            elsif not List.Is_Empty then
               Result.Append (List);
               List.Clear;
            end if;
            First := I + 1;
         end if;
      end loop;
      Files.Free (Whole);
      return Result;
   end Lists_Of;

   ---------------
   -- Keep_List --
   ---------------

   --  Sources is the first of the ask's lists, and the oldest goes.
   procedure Keep_List
     (S : Stores.Store; Asked : Digest_Text; Sources : Word_List)
   is
      Lists  : List_Lists.Vector := Lists_Of (S, Asked);
      Result : Text;
      Unused : Boolean;
      Same   : constant Natural := Lists.Find_Index (Sources);
   begin
      if Same = 1 then
         return;
      elsif Same > 1 then
         Lists.Delete (Same);
      end if;
      Lists.Prepend (Sources);
      for I in 1 .. Natural'Min (Max_Lists, Lists.Last_Index) loop
         for Name of Lists (I) loop
            Unbounded.Append (Result, Name & LF);
         end loop;
         Unbounded.Append (Result, LF);
      end loop;
      Files.Replace
        (Stores.Place (S, "lists", Asked), To_String (Result), Unused);
   end Keep_List;

   --------------
   -- Make_Key --
   --------------

   procedure Make_Key
     (A       : Asks.Ask;
      Sources : Word_List;
      Key     : out Digest_Text;
      Times   : out Word_List;
      Ok      : out Boolean)
   is
      Hash : GNAT.SHA256.Context;
      Hex  : Digest_Text;
   begin
      Key := [others => '0'];
      Times.Clear;
      Ok := True;
      GNAT.SHA256.Update (Hash, Records.Image (Records.Entry_Key, A.Key));
      for Name of Sources loop
         declare
            Path : constant String := Asks.Place_Of (A, Name);
         begin
            if Path = "" then
               Ok := False;
               return;
            end if;
            Times.Append
              (Ali_Texts.Time_Of
                 (Files.Look (Files.Resolved (Path)).Modified));
            Files.Digest (Path, Hex, Ok);
            if not Ok then
               return;
            end if;
            GNAT.SHA256.Update
              (Hash,
               Records.Image
                 (Records.File, Roots.Rooted (Path, To_String (A.Root)))
               & Records.Image (Records.Content, Hex));
         end;
      end loop;
      Key := GNAT.SHA256.Digest (Hash);
   end Make_Key;

   ----------
   -- Read --
   ----------

   --  The entry under the key, which is there.
   procedure Read (Path : String; Key : Digest_Text; Into : in out Stored) is
      Whole : Files.Text_Access;
      Ok    : Boolean;
      E     : Compile_Entries.Layout;
   begin
      Into.Found := True;
      Into.Key := Key;
      Files.Read_Whole (Path, Compile_Entries.Max_Text, Whole, Ok);
      if not Ok then
         return;
      end if;
      E := Compile_Entries.Parse (Whole.all);
      if E.Ok
        and then GNAT.SHA256.Digest (Whole (1 .. E.Covered))
                 = Whole (E.Check.First .. E.Check.Last)
      then
         Into.Intact := True;
         Into.Keys_Equal := Whole (E.Key.First .. E.Key.Last) = Key;
         Into.Ali := +Whole (E.Ali.First .. E.Ali.Last);
         Into.Object := new String'(Whole (E.Object.First .. E.Object.Last));
      end if;
      Files.Free (Whole);
   end Read;

   ----------
   -- Find --
   ----------

   function Find (S : Stores.Store; A : Asks.Ask) return Stored is
      Result : Stored;
      Key    : Digest_Text;
      Times  : Word_List;
      Ok     : Boolean;
   begin
      for Sources of Lists_Of (S, A.Key) loop
         Make_Key (A, Sources, Key, Times, Ok);
         if Ok
           and then Files.Look (Stores.Place (S, "compiles", Key)).Kind
                    /= Files.Missing
         then
            Result.Sources := Sources;
            Result.Times := Times;
            Read (Stores.Place (S, "compiles", Key), Key, Result);
            Posix.Touch (Stores.Place (S, "compiles", Key));
            return Result;
         end if;
      end loop;
      return Result;
   end Find;

   ----------
   -- Keep --
   ----------

   procedure Keep
     (S           : Stores.Store;
      A           : Asks.Ask;
      Key         : Digest_Text;
      Sources     : Word_List;
      Ali, Object : String;
      Ok          : out Boolean) is
   begin
      Ok :=
        Ali'Length <= Compile_Entries.Max_Part
        and then Object'Length <= Compile_Entries.Max_Part;
      if not Ok then
         return;
      end if;
      declare
         Head : constant String := Compile_Entries.Head (Key, Ali, Object);
      begin
         Files.Replace
           (Stores.Place (S, "compiles", Key),
            Head & Records.Image (Records.Checksum, GNAT.SHA256.Digest (Head)),
            Ok);
      end;
      if Ok then
         Keep_List (S, A.Key, Sources);
      end if;
   end Keep;

   procedure Forget (S : Stores.Store; Key : Digest_Text) is
      Unused : Boolean;
   begin
      Unused := Posix.Unlink (Stores.Place (S, "compiles", Key));
   end Forget;

end Adacache.Shell.Compile_Stores;
