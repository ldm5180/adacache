with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Shell.Files;
with Adacache.Shell.Processes;
with Scratch;

package body Tool_Runs is

   package Files renames Adacache.Shell.Files;
   package Processes renames Adacache.Shell.Processes;

   Bin : constant String :=
     Ada.Directories.Full_Name
       (Ada.Directories.Containing_Directory (Ada.Command_Line.Command_Name));

   Tool  : constant String := Bin & "/tool_main";
   Probe : constant String := Bin & "/probe";

   function New_Bench return Bench is
      Top : constant String := Scratch.Fresh;
   begin
      Ada.Directories.Create_Path (Top & "/data");
      return (Top => +Top, Path => +"/usr/bin:/bin", others => <>);
   end New_Bench;

   function Store (B : Bench) return String
   is (To_String (Cache_Of (B)) & "/adacache");

   function Environment (B : Bench) return Word_List is
      Words : Word_List :=
        ["PATH=" & To_String (B.Path),
         "HOME=/none",
         "XDG_CACHE_HOME=" & To_String (Cache_Of (B)),
         "ADACACHE=" & To_String (B.Mode),
         "ADACACHE_RECHECK=" & To_String (B.Recheck)];
   begin
      for Name of Word_List'["PROBE_DECLARED", "PROBE_OTHER"] loop
         if Ada.Environment_Variables.Exists (Name) then
            Words.Append (Name & "=" & Ada.Environment_Variables.Value (Name));
         end if;
      end loop;
      return Words;
   end Environment;

   --  A process begins where its parent is.
   function Run_There
     (B : Bench; Program : String; Words : Word_List) return Integer
   is
      Here : constant String := Ada.Directories.Current_Directory;
      Code : Integer;
   begin
      Ada.Directories.Set_Directory (Top_Dir (B));
      Code :=
        Processes.Run
          (Program,
           Words,
           Environment (B),
           Top_Dir (B) & "/stdout",
           Top_Dir (B) & "/stderr",
           Echo => False);
      Ada.Directories.Set_Directory (Here);
      return Code;
   end Run_There;

   function Tool_Words (B : Bench; Command : Word_List) return Word_List is
      Words : Word_List :=
        ["adacache",
         "run",
         "--name",
         "probe",
         "--read",
         "data",
         "--write",
         "out",
         "--env",
         "PROBE_DECLARED"];
   begin
      if B.Own_Proc then
         Words.Append ("--proc");
      end if;
      Words.Append ("--");
      Words.Append (Probe);
      Words.Append_Vector (Command);
      return Words;
   end Tool_Words;

   function Said (B : Bench) return String
   is (Scratch.Text_Of (Top_Dir (B) & "/stderr"));

   procedure Expect
     (B : Bench; Command : Word_List; Code : Integer; Output : String := "")
   is
      Got     : constant Integer :=
        Run_There (B, Tool, Tool_Words (B, Command));
      What    : constant String := Scratch.Joined (Command);
      Printed : constant String := Scratch.Text_Of (Top_Dir (B) & "/stdout");
   begin
      Assert (Got = Code, What & "exits" & Got'Image & ": " & Said (B));
      Assert
        (Printed = (if Output = "" then "" else Output & ASCII.LF),
         What & "prints " & Printed);
   end Expect;

   procedure Expect_Said (B : Bench; Says : String) is
   begin
      Assert (Scratch.Has (Said (B), Says), Said (B) & " says " & Says);
   end Expect_Said;

   procedure Expect_Plain (B : Bench; Command : Word_List; Code : Integer) is
      Words : Word_List := ["probe"];
   begin
      Words.Append_Vector (Command);
      Assert
        (Run_There (B, Probe, Words) = Code,
         "plainly," & Scratch.Joined (Command));
   end Expect_Plain;

   procedure Expect_Two (B : Bench; Command : Word_List) is
      Line : Text := +"";
   begin
      for Word of Tool_Words (B, Command) loop
         if Word = "adacache" then
            Ada.Strings.Unbounded.Append (Line, "'" & Tool & "'");
         else
            Ada.Strings.Unbounded.Append (Line, " '" & Word & "'");
         end if;
      end loop;
      Assert
        (Run_There
           (B,
            "/bin/sh",
            ["sh",
             "-c",
             To_String (Line)
             & " >one 2>&1 & "
             & To_String (Line)
             & " >two 2>&1; r=$?; wait $! && exit $r"])
         = 0,
         "both pass");
   end Expect_Two;

   procedure Expect_Tool
     (B : Bench; Words : Word_List; Code : Integer; Says : String)
   is
      Whole : Word_List := ["adacache"];
      Got   : Integer;
   begin
      Whole.Append_Vector (Words);
      Got := Run_There (B, Tool, Whole);
      declare
         All_Said : constant String :=
           Scratch.Text_Of (Top_Dir (B) & "/stdout") & Said (B);
      begin
         Assert
           (Got = Code,
            Scratch.Joined (Words) & "exits" & Got'Image & All_Said);
         Assert
           (Says = "" or else Scratch.Has (All_Said, Says),
            All_Said & " says " & Says);
      end;
   end Expect_Tool;

   function Names_Under (B : Bench; Folder : String) return Word_List is
      Names : Word_List;
      Ok    : Boolean;
   begin
      Files.Names_In (Store (B) & "/" & Folder, Names, Ok);
      return Names;
   end Names_Under;

   procedure Expect_Program
     (B : Bench; Program : String; Words : Word_List; Code : Integer)
   is
      Found : constant Integer := Run_There (B, Program, Words);
   begin
      Assert
        (Found = Code,
         Program
         & Found'Image
         & ": "
         & Scratch.Text_Of (Top_Dir (B) & "/stdout")
         & Scratch.Text_Of (Top_Dir (B) & "/stderr"));
   end Expect_Program;

   function Has_Entries (B : Bench) return Boolean
   is (not Names_Under (B, "entries").Is_Empty);

   function Work_Is_Empty (B : Bench) return Boolean
   is (Names_Under (B, "work").Is_Empty);

   procedure Cut_Entries (B : Bench) is
   begin
      for Name of Names_Under (B, "entries") loop
         declare
            Path  : constant String := Store (B) & "/entries/" & Name;
            Whole : constant String := Scratch.Text_Of (Path);
         begin
            Scratch.Put (Path, Whole (1 .. Whole'Last / 2), 8#600#);
         end;
      end loop;
   end Cut_Entries;

end Tool_Runs;
