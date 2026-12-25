--  The C library's calls that GNAT's runtime does not offer.  Linux only.

private with Interfaces.C;
private with Interfaces.C.Strings;
private with System;

package Adacache.Shell.Posix is

   --  What statx says of a path itself, no link followed.
   type File_Facts is record
      Exists         : Boolean := False;
      Mode           : Natural := 0;  --  type and permissions
      Owner, Group   : Long_Long_Integer := 0;
      Inode, Size    : Long_Long_Integer := 0;
      Changed        : Long_Long_Integer := 0;  --  its inode, seconds
      Changed_Nanos  : Natural := 0;
      Modified       : Long_Long_Integer := 0;
      Modified_Nanos : Natural := 0;
   end record;

   function Facts_Of (Path : String) return File_Facts;

   --  This process's user.
   function Own_User return Long_Long_Integer;

   --  The link's target, "" when Path is no link.
   function Read_Link (Path : String) return String;

   function Make_Folder (Path : String; Mode : Natural) return Boolean;
   function Remove_Folder (Path : String) return Boolean;
   function Unlink (Path : String) return Boolean;
   function Rename (From, To : String) return Boolean;

   --  The file's last-modified time is now.
   procedure Touch (Path : String);

   --  A file that must not exist yet, opened to write; -1 when it cannot be.
   function Create_New (Path : String; Mode : Natural) return Integer;

   --  A file opened so that every write goes to its end.
   function Open_To_Append (Path : String; Mode : Natural) return Integer;

   --  Starts Program.  Its input is empty, its output goes to the paths, or
   --  to Output_Pipe when that is not -1 and nowhere else.  Its creation mask
   --  is 022 whatever this process's is, unless it has Own_Mask.  Zero when it
   --  cannot start.
   function Start
     (Program                  : String;
      Arguments, Environment   : Word_List;
      Output_Path, Errors_Path : String;
      Output_Pipe              : Integer := -1;
      Own_Mask                 : Boolean := False) return Integer;

   --  Whether the process has ended, and with what: its exit code, or 128
   --  and the signal's number.
   procedure Reap
     (Process : Integer;
      Wait    : Boolean;
      Ended   : out Boolean;
      Code    : out Integer);

   procedure Make_Pipe (Read_End, Write_End : out Integer; Ok : out Boolean);

   --  This process becomes Program, found on PATH, with this environment.
   --  Returns only when it cannot.
   procedure Become (Arguments : Word_List);

private

   use Interfaces.C;

   package C_Strings renames Interfaces.C.Strings;

   function C_Statx
     (Folder : int;
      Path   : char_array;
      Flags  : int;
      Mask   : unsigned;
      Result : System.Address) return int
   with Import, Convention => C, External_Name => "statx";

   function C_Getuid return unsigned
   with Import, Convention => C, External_Name => "getuid";

   function C_Readlink
     (Path : char_array; Buffer : System.Address; Size : size_t)
      return ptrdiff_t
   with Import, Convention => C, External_Name => "readlink";

   function C_Mkdir (Path : char_array; Mode : unsigned) return int
   with Import, Convention => C, External_Name => "mkdir";

   function C_Rmdir (Path : char_array) return int
   with Import, Convention => C, External_Name => "rmdir";

   function C_Unlink (Path : char_array) return int
   with Import, Convention => C, External_Name => "unlink";

   function C_Rename (From, To : char_array) return int
   with Import, Convention => C, External_Name => "rename";

   function C_Utimensat
     (Folder : int; Path : char_array; Times : System.Address; Flags : int)
      return int
   with Import, Convention => C, External_Name => "utimensat";

   function C_Open (Path : char_array; Flags : int; Mode : unsigned) return int
   with Import, Convention => C_Variadic_2, External_Name => "open";

   function C_Umask (Mask : unsigned) return unsigned
   with Import, Convention => C, External_Name => "umask";

   function C_Pipe2 (Ends : System.Address; Flags : int) return int
   with Import, Convention => C, External_Name => "pipe2";

   function C_Waitpid
     (Process : int; Status : access int; Options : int) return int
   with Import, Convention => C, External_Name => "waitpid";

   function C_Execvp
     (Program : char_array; Arguments : System.Address) return int
   with Import, Convention => C, External_Name => "execvp";

   function C_Spawn
     (Process     : access int;
      Program     : char_array;
      Actions     : System.Address;
      Attributes  : System.Address;
      Arguments   : System.Address;
      Environment : System.Address) return int
   with Import, Convention => C, External_Name => "posix_spawn";

   function C_Actions_Init (Actions : System.Address) return int
   with
     Import,
     Convention    => C,
     External_Name => "posix_spawn_file_actions_init";

   function C_Actions_Destroy (Actions : System.Address) return int
   with
     Import,
     Convention    => C,
     External_Name => "posix_spawn_file_actions_destroy";

   function C_Actions_Open
     (Actions : System.Address;
      File    : int;
      Path    : C_Strings.chars_ptr;
      Flags   : int;
      Mode    : unsigned) return int
   with
     Import,
     Convention    => C,
     External_Name => "posix_spawn_file_actions_addopen";

   function C_Actions_Dup (Actions : System.Address; From, To : int) return int
   with
     Import,
     Convention    => C,
     External_Name => "posix_spawn_file_actions_adddup2";

end Adacache.Shell.Posix;
