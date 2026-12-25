with Ada.Strings.Unbounded;
with GNAT.OS_Lib;

with Adacache.Shell.Posix;

package body Adacache.Shell.Processes is

   package OS renames GNAT.OS_Lib;

   --  How long between looks at a running program's output: short at first,
   --  so that a short program is not held up.
   First_Pause : constant Duration := 0.001;
   Last_Pause  : constant Duration := 0.05;

   ----------
   -- Copy --
   ----------

   --  What From holds past where it was last read, onto To.
   procedure Copy (From, To : OS.File_Descriptor) is
      Buffer : String (1 .. 2**14);
      Length : Integer;
      Unused : Integer;
   begin
      loop
         Length := OS.Read (From, Buffer'Address, Buffer'Length);
         exit when Length <= 0;
         Unused := OS.Write (To, Buffer'Address, Length);
      end loop;
   end Copy;

   ------------
   -- Follow --
   ------------

   --  Copies both files out until the process ends, and what is left then.
   procedure Follow
     (Process : Integer; Output_Path, Errors_Path : String; Code : out Integer)
   is
      Output : constant OS.File_Descriptor :=
        OS.Open_Read (Output_Path, OS.Binary);
      Errors : constant OS.File_Descriptor :=
        OS.Open_Read (Errors_Path, OS.Binary);
      Pause  : Duration := First_Pause;
      Ended  : Boolean;
   begin
      loop
         Posix.Reap (Process, Wait => False, Ended => Ended, Code => Code);
         Copy (Output, OS.Standout);
         Copy (Errors, OS.Standerr);
         exit when Ended;
         delay Pause;
         Pause := Duration'Min (2 * Pause, Last_Pause);
      end loop;
      OS.Close (Output);
      OS.Close (Errors);
   end Follow;

   ----------
   -- Show --
   ----------

   procedure Show (Output_Path, Errors_Path : String) is

      procedure Show_One (Path : String; Onto : OS.File_Descriptor) is
         use type OS.File_Descriptor;
         File : constant OS.File_Descriptor := OS.Open_Read (Path, OS.Binary);
      begin
         if File /= OS.Invalid_FD then
            Copy (File, Onto);
            OS.Close (File);
         end if;
      end Show_One;

   begin
      Show_One (Output_Path, OS.Standout);
      Show_One (Errors_Path, OS.Standerr);
   end Show;

   ---------
   -- Run --
   ---------

   function Run
     (Program                  : String;
      Arguments, Environment   : Word_List;
      Output_Path, Errors_Path : String;
      Echo                     : Boolean;
      Own_Mask                 : Boolean := False) return Integer
   is
      Process : constant Integer :=
        Posix.Start
          (Program,
           Arguments,
           Environment,
           Output_Path,
           Errors_Path,
           Own_Mask => Own_Mask);
      Code    : Integer;
      Ended   : Boolean;
   begin
      if Process = 0 then
         return Not_Started;
      elsif Echo then
         Follow (Process, Output_Path, Errors_Path, Code);
      else
         Posix.Reap (Process, Wait => True, Ended => Ended, Code => Code);
      end if;
      return Code;
   end Run;

   ---------
   -- Ask --
   ---------

   procedure Ask
     (Program                : String;
      Arguments, Environment : Word_List;
      Answer                 : out Text;
      Ok                     : out Boolean)
   is
      Read_End, Write_End, Process, Length, Code : Integer;
      Buffer                                     : String (1 .. 2**14);
      Ended                                      : Boolean;
   begin
      Answer := +"";
      Posix.Make_Pipe (Read_End, Write_End, Ok);
      if not Ok then
         return;
      end if;
      Process :=
        Posix.Start
          (Program,
           Arguments,
           Environment,
           "/dev/null",
           "/dev/null",
           Output_Pipe => Write_End);
      OS.Close (OS.File_Descriptor (Write_End));
      loop
         Length :=
           OS.Read
             (OS.File_Descriptor (Read_End), Buffer'Address, Buffer'Length);
         exit when Length <= 0;
         Ada.Strings.Unbounded.Append (Answer, Buffer (1 .. Length));
      end loop;
      OS.Close (OS.File_Descriptor (Read_End));
      Ok := Process /= 0;
      if Ok then
         Posix.Reap (Process, Wait => True, Ended => Ended, Code => Code);
         Ok := Code = 0 and then Length = 0;
      end if;
   end Ask;

end Adacache.Shell.Processes;
