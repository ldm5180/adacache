with Ada.Directories;
with Ada.Streams;
with GNAT.Directory_Operations;
with GNAT.OS_Lib;
with GNAT.SHA256;

with Adacache.Shell.Posix;

package body Adacache.Shell.Files is

   package OS renames GNAT.OS_Lib;
   package Dirs renames GNAT.Directory_Operations;

   use type OS.File_Descriptor;

   package Sorting is new Word_Lists.Generic_Sorting;

   Kind_Unit     : constant := 8#10000#;
   Ordinary_Bits : constant := 8#10#;
   Folder_Bits   : constant := 8#4#;
   Link_Bits     : constant := 8#12#;

   Private_Folder : constant := 8#700#;

   ----------
   -- Look --
   ----------

   function Look (Path : String) return Status is
      F : constant Posix.File_Facts := Posix.Facts_Of (Path);
   begin
      if not F.Exists then
         return (others => <>);
      end if;
      return
        (Kind          =>
           (case F.Mode / Kind_Unit is
              when Ordinary_Bits => Ordinary,
              when Folder_Bits   => Folder,
              when Link_Bits     => Link,
              when others        => Other),
         Mode          => F.Mode mod Kind_Unit,
         Owner         => F.Owner,
         Group         => F.Group,
         Size          => F.Size,
         Modified      => F.Modified,
         Changed       => F.Changed,
         Changed_Nanos => F.Changed_Nanos,
         Trace         =>
           +(F.Mode'Image
             & F.Inode'Image
             & F.Size'Image
             & F.Changed'Image
             & F.Changed_Nanos'Image
             & F.Modified'Image
             & F.Modified_Nanos'Image));
   end Look;

   function Target (Path : String) return String
   is (Posix.Read_Link (Path));

   ------------
   -- Digest --
   ------------

   procedure Digest (Path : String; Hex : out Digest_Text; Ok : out Boolean) is
      use Ada.Streams;
      Buffer : aliased Stream_Element_Array (1 .. 2**16);
      Hash   : GNAT.SHA256.Context;
      File   : constant OS.File_Descriptor := OS.Open_Read (Path, OS.Binary);
      Length : Integer;
   begin
      Hex := [others => '0'];
      Ok := False;
      if File = OS.Invalid_FD then
         return;
      end if;
      loop
         Length := OS.Read (File, Buffer'Address, Buffer'Length);
         exit when Length <= 0;
         GNAT.SHA256.Update
           (Hash, Buffer (1 .. Stream_Element_Offset (Length)));
      end loop;
      OS.Close (File);
      Ok := Length = 0;
      if Ok then
         Hex := GNAT.SHA256.Digest (Hash);
      end if;
   end Digest;

   --------------
   -- Names_In --
   --------------

   procedure Names_In (Path : String; Names : out Word_List; Ok : out Boolean)
   is
      Dir    : Dirs.Dir_Type;
      Buffer : String (1 .. 1_024);
      Last   : Natural;
   begin
      Names.Clear;
      Ok := False;
      Dirs.Open (Dir, Path);
      loop
         Dirs.Read (Dir, Buffer, Last);
         exit when Last = 0;
         if Buffer (1 .. Last) not in "." | ".." then
            Names.Append (Buffer (1 .. Last));
         end if;
      end loop;
      Dirs.Close (Dir);
      Sorting.Sort (Names);
      Ok := True;
   exception
      when Dirs.Directory_Error =>
         Names.Clear;
   end Names_In;

   ----------
   -- Fill --
   ----------

   --  Reads until Buffer is full or the file ends.  Last is -1 on an error.
   procedure Fill
     (File : OS.File_Descriptor; Buffer : in out String; Last : out Integer)
   is
      Length : Integer;
   begin
      Last := 0;
      while Last < Buffer'Last loop
         Length :=
           OS.Read (File, Buffer (Last + 1)'Address, Buffer'Last - Last);
         exit when Length = 0;
         if Length < 0 then
            Last := -1;
            return;
         end if;
         Last := Last + Length;
      end loop;
   end Fill;

   ----------------
   -- Read_Whole --
   ----------------

   procedure Read_Whole
     (Path : String; Limit : Natural; Text : out Text_Access; Ok : out Boolean)
   is
      File   : constant OS.File_Descriptor := OS.Open_Read (Path, OS.Binary);
      Buffer : Text_Access;
      Last   : Integer;
   begin
      Text := null;
      Ok := False;
      if File = OS.Invalid_FD then
         return;
      end if;
      Buffer := new String (1 .. Limit + 1);
      Fill (File, Buffer.all, Last);
      OS.Close (File);
      Ok := Last in 0 .. Limit;
      if Ok then
         Text := new String'(Buffer (1 .. Last));
      end if;
      Free (Buffer);
   end Read_Whole;

   -------------
   -- Part_Of --
   -------------

   function Part_Of
     (Path : String; Offset : Long_Long_Integer; Length : Natural)
      return String
   is
      File   : constant OS.File_Descriptor := OS.Open_Read (Path, OS.Binary);
      Buffer : String (1 .. Length);
      Last   : Integer := 0;
   begin
      if File = OS.Invalid_FD then
         return "";
      end if;
      OS.Lseek (File, Long_Integer (Offset), OS.Seek_Set);
      Fill (File, Buffer, Last);
      OS.Close (File);
      return Buffer (1 .. Integer'Max (0, Last));
   end Part_Of;

   -----------------
   -- Write_Close --
   -----------------

   procedure Write_Close
     (File : OS.File_Descriptor; Text : String; Ok : out Boolean)
   is
      Written : constant Integer :=
        (if Text = ""
         then 0
         else OS.Write (File, Text (Text'First)'Address, Text'Length));
      Closed  : Boolean;
   begin
      OS.Close (File, Closed);
      Ok := Closed and then Written = Text'Length;
   end Write_Close;

   -------------
   -- Replace --
   -------------

   procedure Replace
     (Path, Text : String; Ok : out Boolean; Mode : Natural := Private_File)
   is
      Process : constant String :=
        Integer'Image (-OS.Pid_To_Integer (OS.Current_Process_Id));
      Beside  : constant String := Path & Process;
      File    : Integer;
      Unused  : Boolean;
   begin
      --  One left by a dead process of the same number goes first.
      Unused := Posix.Unlink (Beside);
      File := Posix.Create_New (Beside, Mode);
      Ok := File >= 0;
      if Ok then
         Write_Close (OS.File_Descriptor (File), Text, Ok);
         Ok := Ok and then Posix.Rename (Beside, Path);
      end if;
      if not Ok then
         Unused := Posix.Unlink (Beside);
      end if;
   end Replace;

   ------------
   -- Append --
   ------------

   procedure Append (Path, Text : String; Ok : out Boolean) is
      File : constant Integer := Posix.Open_To_Append (Path, Private_File);
   begin
      Ok := File >= 0;
      if Ok then
         Write_Close (OS.File_Descriptor (File), Text, Ok);
      end if;
   end Append;

   ------------------
   -- Make_Private --
   ------------------

   procedure Make_Private (Path : String; Ok : out Boolean) is
      Above : constant String := Ada.Directories.Containing_Directory (Path);
   begin
      Ok := Look (Resolved (Path)).Kind = Folder;
      if not Ok and then Above /= Path then
         Make_Private (Above, Ok);
         Ok := Ok and then Posix.Make_Folder (Path, Private_Folder);
         --  Another process may have made it meanwhile.
         Ok := Ok or else Look (Path).Kind = Folder;
      end if;
   end Make_Private;

   -----------------
   -- Remove_Tree --
   -----------------

   procedure Remove_Tree (Path : String; Ok : out Boolean) is
      Names   : Word_List;
      Removed : Boolean;
   begin
      if Look (Path).Kind /= Folder then
         Ok := Look (Path).Kind = Missing or else Posix.Unlink (Path);
         return;
      end if;
      Names_In (Path, Names, Ok);
      for Name of Names loop
         Remove_Tree (Path & "/" & Name, Removed);
         Ok := Ok and then Removed;
      end loop;
      Ok := Posix.Remove_Folder (Path) and then Ok;
   end Remove_Tree;

   --------------
   -- Absolute --
   --------------

   function Trimmed (Path : String) return String
   is (if Path'Length > 1 and then Path (Path'Last) = '/'
       then Path (Path'First .. Path'Last - 1)
       else Path);

   function Absolute (Path, Working_Dir : String) return String
   is (Trimmed
         (OS.Normalize_Pathname (Path, Working_Dir, Resolve_Links => False)));

   function Resolved (Path : String) return String
   is (Trimmed (OS.Normalize_Pathname (Path, Resolve_Links => True)));

end Adacache.Shell.Files;
