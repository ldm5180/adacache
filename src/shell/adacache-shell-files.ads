--  Files as the cache needs them: what a path is without following a link,
--  a digest of the bytes, a whole write or none.

with Ada.Unchecked_Deallocation;

package Adacache.Shell.Files is

   type File_Kind is (Missing, Ordinary, Folder, Link, Other);

   type Status is record
      Kind          : File_Kind := Missing;
      Mode          : Natural := 0;  --  the permissions
      Owner, Group  : Long_Long_Integer := 0;
      Size          : Long_Long_Integer := 0;
      Modified      : Long_Long_Integer := 0;  --  seconds
      Changed       : Long_Long_Integer := 0;  --  its inode, seconds
      Changed_Nanos : Natural := 0;
      Trace         : Text;
   end record;

   function Look (Path : String) return Status;

   --  Changes with any write to the file, even one that puts back its size,
   --  its bytes and its time: it holds the time its inode last changed.
   function Stamp (S : Status) return String
   is (To_String (S.Trace));

   --  A was last changed before B was, by the time that cannot be set.
   function Is_Older (A, B : Status) return Boolean
   is (A.Changed < B.Changed
       or else (A.Changed = B.Changed
                and then A.Changed_Nanos < B.Changed_Nanos));

   --  Where the link at Path leads.
   function Target (Path : String) return String;

   --  SHA-256 of the file's bytes.
   procedure Digest (Path : String; Hex : out Digest_Text; Ok : out Boolean);

   --  The names in a folder, sorted by their bytes.
   procedure Names_In (Path : String; Names : out Word_List; Ok : out Boolean);

   type Text_Access is access String;
   procedure Free is new Ada.Unchecked_Deallocation (String, Text_Access);

   --  All of the file, from index 1, when it is Limit bytes or fewer; null
   --  and not Ok otherwise.
   procedure Read_Whole
     (Path  : String;
      Limit : Natural;
      Text  : out Text_Access;
      Ok    : out Boolean);

   --  The Length bytes at Offset, fewer at the file's end.
   function Part_Of
     (Path : String; Offset : Long_Long_Integer; Length : Natural)
      return String;

   Private_File   : constant := 8#600#;
   --  Less what the user's mask takes.
   Shared_File    : constant := 8#666#;
   Shared_Program : constant := 8#777#;

   --  Text becomes the file at Path, whole or not at all: it is written
   --  beside it, then renamed.
   procedure Replace
     (Path, Text : String; Ok : out Boolean; Mode : Natural := Private_File);

   --  Text at the end of the file, in one write.
   procedure Append (Path, Text : String; Ok : out Boolean);

   --  A folder of the owner's alone, and those above it that are missing.
   procedure Make_Private (Path : String; Ok : out Boolean);

   --  Path and all under it.  A link goes; what it leads to stays.
   procedure Remove_Tree (Path : String; Ok : out Boolean);

   --  A path from the root with no "." or ".." or doubled slash in it, by
   --  its words alone, or with every link resolved.
   function Absolute (Path, Working_Dir : String) return String;
   function Resolved (Path : String) return String;

end Adacache.Shell.Files;
