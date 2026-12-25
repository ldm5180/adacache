with Ada.Strings.Fixed;
with Interfaces;

package body Adacache.Shell.Posix is

   At_Working_Folder : constant int := -100;
   No_Follow         : constant int := 16#100#;
   Basic_Facts       : constant unsigned := 16#7FF#;

   Write_Only    : constant int := 8#1#;
   Create        : constant int := 8#100#;
   Exclusive     : constant int := 8#200#;
   Truncate      : constant int := 8#1000#;
   Append        : constant int := 8#2000#;
   Close_On_Exec : constant int := 8#2000000#;

   No_Hang : constant int := 1;

   Child_Mask : constant unsigned := 8#022#;

   --  The kernel's struct statx, one layout on every architecture.
   type Time_Facts is record
      Seconds : Interfaces.Integer_64 := 0;
      Nanos   : Interfaces.Unsigned_32 := 0;
      Unused  : Interfaces.Integer_32 := 0;
   end record
   with Convention => C;

   type Spare_Words is array (1 .. 14) of Interfaces.Unsigned_64
   with Convention => C;

   type Statx_Buffer is record
      Mask, Block_Size                     : Interfaces.Unsigned_32 := 0;
      Attributes                           : Interfaces.Unsigned_64 := 0;
      Links, Owner, Group                  : Interfaces.Unsigned_32 := 0;
      Mode, Unused                         : Interfaces.Unsigned_16 := 0;
      Inode, Size, Blocks, Attributes_Mask : Interfaces.Unsigned_64 := 0;
      Accessed, Born, Changed, Modified    : Time_Facts;
      Spare                                : Spare_Words := [others => 0];
      Room                                 : Spare_Words := [others => 0];
   end record
   with Convention => C;

   function Has_Nul (Path : String) return Boolean
   is (Ada.Strings.Fixed.Index (Path, [1 => ASCII.NUL]) > 0);

   --------------
   -- Facts_Of --
   --------------

   function Facts_Of (Path : String) return File_Facts is
      B : aliased Statx_Buffer;
   begin
      if Has_Nul (Path)
        or else C_Statx
                  (At_Working_Folder,
                   To_C (Path),
                   No_Follow,
                   Basic_Facts,
                   B'Address)
                /= 0
      then
         return (others => <>);
      end if;
      return
        (Exists         => True,
         Mode           => Natural (B.Mode),
         Owner          => Long_Long_Integer (B.Owner),
         Group          => Long_Long_Integer (B.Group),
         Inode          =>
           Long_Long_Integer (Interfaces.Shift_Right (B.Inode, 1)),
         Size           => Long_Long_Integer (B.Size),
         Changed        => Long_Long_Integer (B.Changed.Seconds),
         Changed_Nanos  => Natural (B.Changed.Nanos),
         Modified       => Long_Long_Integer (B.Modified.Seconds),
         Modified_Nanos => Natural (B.Modified.Nanos));
   end Facts_Of;

   function Own_User return Long_Long_Integer
   is (Long_Long_Integer (C_Getuid));

   ---------------
   -- Read_Link --
   ---------------

   function Read_Link (Path : String) return String is
      Buffer : aliased String (1 .. 4_096) := [others => ' '];
      Length : ptrdiff_t;
   begin
      if Has_Nul (Path) then
         return "";
      end if;
      Length := C_Readlink (To_C (Path), Buffer'Address, Buffer'Length);
      return Buffer (1 .. Integer'Max (0, Integer (Length)));
   end Read_Link;

   -----------------
   -- Make_Folder --
   -----------------

   function Make_Folder (Path : String; Mode : Natural) return Boolean
   is (C_Mkdir (To_C (Path), unsigned (Mode)) = 0);

   function Remove_Folder (Path : String) return Boolean
   is (C_Rmdir (To_C (Path)) = 0);

   function Unlink (Path : String) return Boolean
   is (C_Unlink (To_C (Path)) = 0);

   function Rename (From, To : String) return Boolean
   is (C_Rename (To_C (From), To_C (To)) = 0);

   function Create_New (Path : String; Mode : Natural) return Integer
   is (Integer
         (C_Open
            (To_C (Path),
             Write_Only + Create + Exclusive + Close_On_Exec,
             unsigned (Mode))));

   function Open_To_Append (Path : String; Mode : Natural) return Integer
   is (Integer
         (C_Open
            (To_C (Path),
             Write_Only + Create + Append + Close_On_Exec,
             unsigned (Mode))));

   ---------------
   -- Make_Pipe --
   ---------------

   procedure Make_Pipe (Read_End, Write_End : out Integer; Ok : out Boolean) is
      type Two is array (1 .. 2) of int with Convention => C;
      Ends : aliased Two := [others => -1];
   begin
      Ok := C_Pipe2 (Ends'Address, Close_On_Exec) = 0;
      Read_End := Integer (Ends (1));
      Write_End := Integer (Ends (2));
   end Make_Pipe;

   --  A list as C takes it: pointers, a null one last.
   type Pointers is new C_Strings.chars_ptr_array;

   function To_Pointers (Words : Word_List) return Pointers is
      Result : Pointers (0 .. size_t (Words.Length)) :=
        [others => C_Strings.Null_Ptr];
      I      : size_t := 0;
   begin
      for Word of Words loop
         Result (I) := C_Strings.New_String (Word);
         I := I + 1;
      end loop;
      return Result;
   end To_Pointers;

   procedure Free (List : in out Pointers) is
   begin
      for P of List loop
         C_Strings.Free (P);
      end loop;
   end Free;

   --  Room for glibc's posix_spawn_file_actions_t, and to spare.
   type Actions_Room is array (1 .. 64) of Interfaces.Unsigned_64;

   -----------
   -- Start --
   -----------

   function Start
     (Program                  : String;
      Arguments, Environment   : Word_List;
      Output_Path, Errors_Path : String;
      Output_Pipe              : Integer := -1;
      Own_Mask                 : Boolean := False) return Integer
   is
      Room     : aliased Actions_Room := [others => 0];
      Process  : aliased int := 0;
      Argument : Pointers := To_Pointers (Arguments);
      Variable : Pointers := To_Pointers (Environment);
      Empty    : C_Strings.chars_ptr := C_Strings.New_String ("/dev/null");
      Output   : C_Strings.chars_ptr := C_Strings.New_String (Output_Path);
      Errors   : C_Strings.chars_ptr := C_Strings.New_String (Errors_Path);
      Writing  : constant int := Write_Only + Create + Truncate;
      Failed   : int := C_Actions_Init (Room'Address);
      Mask     : unsigned;
      Unused   : int;
   begin
      if Failed = 0 then
         Failed := C_Actions_Open (Room'Address, 0, Empty, 0, 0);
      end if;
      if Failed = 0 then
         Failed :=
           (if Output_Pipe >= 0
            then C_Actions_Dup (Room'Address, int (Output_Pipe), 1)
            else C_Actions_Open (Room'Address, 1, Output, Writing, 8#600#));
      end if;
      if Failed = 0 then
         Failed := C_Actions_Open (Room'Address, 2, Errors, Writing, 8#600#);
      end if;
      if Failed = 0 then
         Mask := C_Umask (Child_Mask);
         if Own_Mask then
            Unused := int (C_Umask (Mask));
         end if;
         Failed :=
           C_Spawn
             (Process'Access,
              To_C (Program),
              Room'Address,
              System.Null_Address,
              Argument'Address,
              Variable'Address);
         Unused := int (C_Umask (Mask));
      end if;
      Unused := C_Actions_Destroy (Room'Address);
      Free (Argument);
      Free (Variable);
      C_Strings.Free (Empty);
      C_Strings.Free (Output);
      C_Strings.Free (Errors);
      return (if Failed = 0 then Integer (Process) else 0);
   end Start;

   ----------
   -- Reap --
   ----------

   procedure Reap
     (Process : Integer;
      Wait    : Boolean;
      Ended   : out Boolean;
      Code    : out Integer)
   is
      Status : aliased int := 0;
      Result : int;
   begin
      loop
         Result :=
           C_Waitpid
             (int (Process), Status'Access, (if Wait then 0 else No_Hang));
         exit when not Wait or else Result /= -1;
      end loop;
      Ended := Result /= 0;
      Code :=
        (if Result = -1
         then 255
         elsif Status mod 128 = 0
         then Integer (Status / 256 mod 256)
         else 128 + Integer (Status mod 128));
   end Reap;

   ------------
   -- Become --
   ------------

   procedure Touch (Path : String) is
      At_Current_Folder : constant int := -100;
      Unused            : int;
   begin
      Unused :=
        C_Utimensat (At_Current_Folder, To_C (Path), System.Null_Address, 0);
   end Touch;

   procedure Become (Arguments : Word_List) is
      Argument : Pointers := To_Pointers (Arguments);
      Unused   : int;
   begin
      Unused := C_Execvp (To_C (Arguments.First_Element), Argument'Address);
      Free (Argument);
   end Become;

end Adacache.Shell.Posix;
