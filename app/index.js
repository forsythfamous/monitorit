// A tiny web app with three pages: / works, /missing does not exist (404) and /error breaks (500).
const http = require('http');
const port = process.env.PORT || 8080;

http.createServer((req, res) => {
  if (req.url === '/') {
    res.end('Hello from MonitorIt!');
  } else if (req.url === '/error') {
    console.log('ERROR: something went wrong on /error');
    res.statusCode = 500;
    res.end('Something went wrong');
  } else {
    res.statusCode = 404;
    res.end('Not found');
  }
}).listen(port, () => console.log('Listening on port ' + port));
