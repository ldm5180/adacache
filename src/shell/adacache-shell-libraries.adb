with Ada.Strings.Unbounded;

with Adacache.Elf;
with Adacache.Loader_Lines;
with Adacache.Shell.Files;
with Adacache.Shell.Processes;

package body Adacache.Shell.Libraries is

   package Unbounded renames Ada.Strings.Unbounded;

   New_Line : constant Character := ASCII.LF;

   ----------------
   -- Find_Loader --
   ----------------

   --  The dynamic loader a program asks for, "" for a static one.
   procedure Find_Loader (Path : String; Loader : out Text; Ok : out Boolean)
   is
      Head  : constant String := Files.Part_Of (Path, 0, Elf.Head_Size);
      Table : Elf.Table_Place;
      Found : Elf.Interpreter_Place;
   begin
      Loader := +"";
      if Head'Length = Elf.Head_Size then
         Table := Elf.Program_Table (Head);
      end if;
      if Table.Ok then
         declare
            Size : constant Natural := Table.Count * Elf.Entry_Size;
            Text : constant String := Files.Part_Of (Path, Table.Offset, Size);
         begin
            if Text'Length = Size then
               Found := Elf.Interpreter (Text);
            end if;
         end;
      end if;
      Ok := Found.Ok;
      if Found.Ok and then Found.Dynamic then
         Loader := +Files.Part_Of (Path, Found.Offset, Found.Length - 1);
      end if;
   end Find_Loader;

   ----------------
   -- Take_Lines --
   ----------------

   --  The files in the loader's Answer for the program at Path.
   procedure Take_Lines
     (Path, Answer : String; Found : in out Word_List; Problem : in out Text)
   is
      First : Positive := 1;
      Last  : Natural;
   begin
      while Problem = "" and then First <= Answer'Last loop
         Last := First - 1;
         while Last < Answer'Last and then Answer (Last + 1) /= New_Line loop
            Last := Last + 1;
         end loop;
         declare
            Line : constant String (1 .. Last - First + 1) :=
              Answer (First .. Last);
            Read : constant Loader_Lines.Line_Found :=
              Loader_Lines.Read (Line);
         begin
            case Read.Kind is
               when Loader_Lines.Library    =>
                  Found.Append (Line (Read.First .. Read.Last));

               when Loader_Lines.Kernel_Own =>
                  null;

               when Loader_Lines.Missing    =>
                  Problem := +(Path & " lacks a library:" & Line);

               when Loader_Lines.Strange    =>
                  Problem := +(Path & ": the loader says " & Line);
            end case;
         end;
         First := Last + 2;
      end loop;
   end Take_Lines;

   ----------
   -- List --
   ----------

   procedure List
     (Path        : String;
      Environment : Word_List;
      Found       : out Word_List;
      Problem     : out Text)
   is
      Loader, Answer : Text;
      Ok             : Boolean;
   begin
      Found.Clear;
      Problem := +"";
      Find_Loader (Path, Loader, Ok);
      if not Ok then
         Problem := +(Path & " is not a program this can read");
      elsif Loader /= "" then
         Found.Append (To_String (Loader));
         Processes.Ask
           (To_String (Loader),
            [To_String (Loader), "--list", Path],
            Environment,
            Answer,
            Ok);
         if Ok then
            Take_Lines (Path, Unbounded.To_String (Answer), Found, Problem);
         else
            Problem := +(Path & ": its libraries cannot be listed");
         end if;
      end if;
   end List;

end Adacache.Shell.Libraries;
