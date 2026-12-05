# Sadece lokal geliştirme ve test için. Canlı imaj kök dizindeki Dockerfile'dır.
# Resmi imaj development/test gem'lerini kurmuyor; testleri koşabilmek için burada kuruyoruz.
FROM redmine:6.1

RUN apt-get update \
 && apt-get install -y --no-install-recommends build-essential libpq-dev libyaml-dev pkg-config \
 && rm -rf /var/lib/apt/lists/*

# Gemfile, hangi DB gem'inin kurulacağına database.yml'ye bakarak karar veriyor.
COPY database.yml /usr/src/redmine/config/database.yml

RUN bundle config unset --local without \
 && bundle install --jobs 4
