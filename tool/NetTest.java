import java.net.*; import java.io.*;
public class NetTest {
  public static void main(String[] a) throws Exception {
    ServerSocket ss = new ServerSocket(0, 1, InetAddress.getByName("127.0.0.1"));
    int port = ss.getLocalPort();
    Thread t = new Thread(() -> { try (Socket s = ss.accept(); OutputStream o = s.getOutputStream()) { o.write("hi".getBytes()); o.flush(); } catch (Exception e) { System.out.println("acceptor: " + e); } });
    t.start();
    try (Socket c = new Socket("127.0.0.1", port)) {
      c.setSoTimeout(3000);
      int r = c.getInputStream().read();
      System.out.println("CLIENT GOT: " + (char) r);
    }
    t.join(); ss.close();
  }
}
