requires 'perl', '5.042';
requires 'JSON::MaybeXS';
requires 'Markdown::Perl';
requires 'Mojo::DOM58';
requires 'Path::Tiny';
requires 'Plack';
requires 'Plack::Builder';
requires 'Plack::App::GitHubPages::Faux';
requires 'Plack::Middleware::Headers';
requires 'Template';
requires 'YAML::PP';

on test => sub {
  requires 'Archive::Zip';
  requires 'HTTP::Request::Common';
  requires 'Importer';
  requires 'Test2::Require::Module';
  requires 'Test2::Tools::HTTP';
  requires 'Test2::V0';
};
