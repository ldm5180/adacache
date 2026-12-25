--  The command the tool's tests run: it does one thing, and exits 1 when that
--  cannot be done.

with Ada.Command_Line; use Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Text_IO;      use Ada.Text_IO;
with GNAT.OS_Lib;
with GNAT.Sockets;     use GNAT.Sockets;

procedure Probe is

   Verb : constant String := Argument (1);
   Word : constant String := (if Argument_Count > 1 then Argument (2) else "");

   procedure Show (Path : String) is
      File : File_Type;
   begin
      Open (File, In_File, Path);
      while not End_Of_File (File) loop
         Put_Line (Get_Line (File));
      end loop;
      Close (File);
   end Show;

   --  That it can be read, and holds something.
   procedure See (Path : String) is
      File : File_Type;
      Line : String (1 .. 1);
      Last : Natural;
   begin
      Open (File, In_File, Path);
      Get_Line (File, Line, Last);
      Close (File);
      if Last = 0 then
         raise Data_Error;
      end if;
   end See;

   procedure Write (Path : String) is
      File : File_Type;
   begin
      Create (File, Out_File, Path);
      Close (File);
   end Write;

   --  A connection to a socket of its own, on this machine.
   procedure Listen is
      Server, Client : Socket_Type;
      Address        : Sock_Addr_Type := (Family_Inet, Loopback_Inet_Addr, 0);
   begin
      Create_Socket (Server);
      Bind_Socket (Server, Address);
      Address := Get_Socket_Name (Server);
      Listen_Socket (Server);
      Create_Socket (Client);
      Connect_Socket (Client, Address);
   end Listen;

   --  A connection to where a service of this machine's would be.
   procedure Connect is
      Client : Socket_Type;
   begin
      Create_Socket (Client);
      Connect_Socket (Client, (Family_Inet, Inet_Addr ("192.0.2.1"), 9));
   end Connect;

begin
   if Verb = "print" then
      Put_Line (Word);
   elsif Verb = "exit" then
      GNAT.OS_Lib.OS_Exit (Integer'Value (Word));
   elsif Verb = "read" then
      Show (Word);
   elsif Verb = "see" then
      See (Word);
   elsif Verb = "write" then
      Write (Word);
   elsif Verb = "env" then
      Put_Line (Ada.Environment_Variables.Value (Word));
   elsif Verb = "listen" then
      Listen;
   elsif Verb = "connect" then
      Connect;
   else
      Set_Exit_Status (2);
   end if;
exception
   when others =>
      Set_Exit_Status (1);
end Probe;
