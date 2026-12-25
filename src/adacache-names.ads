--  The words a command's name and a digest may be.  A name is written into
--  the journal and onto the terminal, so it is one plain word.

package Adacache.Names
  with Pure, SPARK_Mode
is

   Max_Name      : constant := 100;
   Digest_Length : constant := 64;

   --  Letters, digits, '.', '_' and '-', a letter or digit first.
   function Is_Name (Text : String) return Boolean
   is (Text'Length in 1 .. Max_Name
       and then Text (Text'First) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9'
       and then (for all C of Text =>
                   C
                   in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '.' | '_' | '-'));

   --  SHA-256 as GNAT.SHA256 prints it.
   function Is_Digest (Text : String) return Boolean
   is (Text'Length = Digest_Length
       and then (for all C of Text => C in '0' .. '9' | 'a' .. 'f'));

end Adacache.Names;
